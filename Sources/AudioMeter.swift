import AVFoundation
import Combine
import Foundation

/// Listens to the default microphone and turns the sound into an estimated dB level.
///
/// How it works:
/// 1. The mic hands us small chunks of sound samples (~12 chunks a second).
/// 2. Each chunk goes through an A-weighting filter, so low hums count as little as they do
///    to human ears (and to the Apple Watch). Then we take the RMS, the "average strength".
/// 3. 20 * log10(rms) gives dBFS: 0 is the loudest the mic can capture, quiet rooms are around -70.
/// 4. Adding a fixed offset turns that into an everyday dBA number (quiet room ~30, talking ~60).
/// 5. The number is averaged over about a second, so it settles like the Watch's does.
///    Like the Apple Watch, this is an estimate. The calibration setting nudges it.
final class AudioMeter: ObservableObject {
    struct Sample: Identifiable {
        let date: Date
        let db: Double
        var id: Date { date }
    }

    /// Smoothed level shown on screen.
    @Published private(set) var level: Double = 0
    @Published private(set) var isRunning = false
    @Published private(set) var permissionDenied = false
    /// One sample per second, last 10 minutes.
    @Published private(set) var history: [Sample] = []
    @Published private(set) var todayPeak: Double = 0
    @Published private(set) var todayAverage: Double = 0
    /// One average per minute, last hour. The widget draws its chart from this.
    private(set) var lastHour: [WidgetSnapshot.Minute] = []

    /// User calibration, added on top of the base offset.
    @Published var calibration: Double {
        didSet { UserDefaults.standard.set(calibration, forKey: "calibration") }
    }

    /// Maps the mic's A-weighted dBFS to an everyday dBA scale. Tuned against an
    /// Apple Watch Series 8 on a 16-inch MacBook Pro; other Macs may need the
    /// Calibration setting.
    private let baseOffset: Double = 110

    private let engine = AVAudioEngine()
    /// Smoothed sound energy (not dB).
    private var smoothed: Double = 0
    /// 1 second, the "Slow" setting on sound-level meters.
    private let slowTimeConstant: Double = 1.0
    private var secondEnergy: Double = 0
    private var secondCount = 0
    private var secondStart = Date()
    private var minuteEnergy: Double = 0
    private var minuteCount = 0
    private var minuteStart = Date()
    private var todayEnergy: Double = 0
    private var todayCount = 0
    private var today = Calendar.current.startOfDay(for: Date())
    private var configObserver: NSObjectProtocol?

    init() {
        calibration = UserDefaults.standard.double(forKey: "calibration")
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            // Input device changed (AirPods, external mic). Restart on the new one.
            guard let self, self.isRunning else { return }
            self.stop()
            self.start()
        }
    }

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            startEngine()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async {
                    if granted { self.startEngine() } else { self.permissionDenied = true }
                }
            }
        default:
            permissionDenied = true
        }
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
        minuteEnergy = 0
        minuteCount = 0
        smoothed = 0
        level = 0
    }

    private func startEngine() {
        permissionDenied = false
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return }

        input.removeTap(onBus: 0)
        let filter = AWeightingFilter(sampleRate: format.sampleRate)
        let sampleRate = format.sampleRate
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard let data = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            guard n > 0 else { return }
            var sum: Float = 0
            for i in 0..<n {
                let y = filter.process(data[i])
                sum += y * y
            }
            let rms = sqrt(sum / Float(n))
            let dbfs = 20 * log10(max(Double(rms), 1e-7))
            let seconds = Double(n) / sampleRate
            DispatchQueue.main.async { self?.ingest(dbfs: dbfs, seconds: seconds) }
        }

        do {
            engine.prepare()
            try engine.start()
            minuteStart = Date()
            isRunning = true
        } catch {
            input.removeTap(onBus: 0)
            isRunning = false
        }
    }

    /// The average level over the last few seconds, from the per-second history.
    /// Averages sound energy, not dB numbers, like a sound level meter.
    func recentAverage(seconds: Int) -> Double {
        let recent = history.suffix(seconds)
        guard !recent.isEmpty else { return level }
        let energy = recent.reduce(0) { $0 + pow(10, $1.db / 10) } / Double(recent.count)
        return 10 * log10(energy)
    }

    private func ingest(dbfs: Double, seconds: Double) {
        guard isRunning else { return }
        let db = min(max(dbfs + baseOffset + calibration, 0), 130)

        // "Slow" averaging from sound-level meters: each reading blends the last second of
        // sound energy, so a cough or a door nudges the number instead of making it jump.
        let energy = pow(10, db / 10)
        if smoothed == 0 { smoothed = energy }
        smoothed += (energy - smoothed) * (1 - exp(-seconds / slowTimeConstant))
        level = 10 * log10(smoothed)

        // Average sound energy (not the dB numbers) over each second, the way sound meters do.
        secondEnergy += pow(10, db / 10)
        secondCount += 1
        let now = Date()
        guard now.timeIntervalSince(secondStart) >= 1 else { return }

        let secondDb = 10 * log10(secondEnergy / Double(secondCount))
        secondEnergy = 0
        secondCount = 0
        secondStart = now

        history.append(Sample(date: now, db: secondDb))
        if history.count > 600 { history.removeFirst(history.count - 600) }

        minuteEnergy += pow(10, secondDb / 10)
        minuteCount += 1
        if now.timeIntervalSince(minuteStart) >= 60 {
            lastHour.append(.init(date: now, db: 10 * log10(minuteEnergy / Double(minuteCount))))
            lastHour.removeAll { now.timeIntervalSince($0.date) > 3600 }
            minuteEnergy = 0
            minuteCount = 0
            minuteStart = now
        }

        let day = Calendar.current.startOfDay(for: now)
        if day != today {
            today = day
            todayEnergy = 0
            todayCount = 0
            todayPeak = 0
        }
        todayEnergy += pow(10, secondDb / 10)
        todayCount += 1
        todayAverage = 10 * log10(todayEnergy / Double(todayCount))
        todayPeak = max(todayPeak, secondDb)
    }
}
