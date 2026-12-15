import Combine
import Foundation
import WidgetKit

/// Keeps the desktop widget up to date. Every 5 seconds while listening, and whenever
/// listening starts or stops, it saves a snapshot and asks the widget to redraw.
/// 5 seconds is as often as macOS redraws a widget at its app's request.
final class WidgetBridge {
    static let kind = "DecibelWidget"
    static let interval: TimeInterval = 5

    private let meter: AudioMeter
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(meter: AudioMeter) {
        self.meter = meter
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            guard let self, self.meter.isRunning else { return }
            self.push()
        }
        timer?.tolerance = 1
        meter.$isRunning
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.push() } }
            .store(in: &cancellables)
    }

    func push() {
        // The widget shows the average of the last 5 seconds, so it reflects the room
        // rather than one passing moment.
        WidgetSnapshot(updated: Date(),
                       isListening: meter.isRunning,
                       level: meter.recentAverage(seconds: Int(Self.interval)),
                       todayAverage: meter.todayAverage,
                       todayPeak: meter.todayPeak,
                       lastHour: meter.lastHour).save()
        WidgetCenter.shared.reloadTimelines(ofKind: Self.kind)
    }
}
