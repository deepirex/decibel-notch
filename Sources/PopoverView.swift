import Charts
import ServiceManagement
import SwiftUI

final class AppState: ObservableObject {
    @Published var showInNotch: Bool {
        didSet { UserDefaults.standard.set(showInNotch, forKey: "showInNotch") }
    }

    init() {
        showInNotch = UserDefaults.standard.object(forKey: "showInNotch") as? Bool ?? true
    }
}

struct PopoverView: View {
    @ObservedObject var meter: AudioMeter
    @ObservedObject var state: AppState
    let onPauseToggle: () -> Void

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    private var recent: [AudioMeter.Sample] { Array(meter.history.suffix(300)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if meter.permissionDenied {
                permissionNote
            } else {
                chart
                stats
            }
            Divider().opacity(0.5)
            settings
            Divider().opacity(0.5)
            footer
        }
        .padding(18)
        .frame(width: 300)
    }

    private var header: some View {
        let loudness = Loudness(meter.level)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(meter.isRunning ? "\(Int(meter.level.rounded()))" : "–")
                    .font(.system(size: 52, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: meter.level))
                    .animation(.easeOut(duration: 0.2), value: Int(meter.level.rounded()))
                Text("dB")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                if meter.isRunning {
                    Text(loudness.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.color(for: meter.level))
                }
            }
            Text(meter.isRunning ? loudness.detail : "Paused. The microphone is off.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last 5 minutes")
                .font(.caption)
                .foregroundStyle(.secondary)
            Chart {
                ForEach(recent) { s in
                    AreaMark(x: .value("Time", s.date), yStart: .value("Floor", 20), yEnd: .value("dB", s.db))
                        .foregroundStyle(LinearGradient(colors: [Palette.ok.opacity(0.35), Palette.ok.opacity(0.02)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", s.date), y: .value("dB", s.db))
                        .foregroundStyle(Palette.ok)
                        .lineStyle(StrokeStyle(lineWidth: 1.6))
                        .interpolationMethod(.monotone)
                }
                RuleMark(y: .value("Limit", 80))
                    .foregroundStyle(Palette.loud.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            .chartYScale(domain: 20...100)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading, values: [40, 60, 80]) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel()
                }
            }
            .frame(height: 90)
            .overlay {
                if recent.count < 3 {
                    Text("Listening…").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 28) {
            stat("Today's average", meter.todayAverage)
            stat("Today's peak", meter.todayPeak)
        }
    }

    private func stat(_ title: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value > 0 ? "\(Int(value.rounded())) dB" : "–")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
    }

    private var permissionNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Decibel needs the microphone to hear the room. Sound is measured on your Mac and never recorded.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Microphone Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            settingRow("Show in notch", isOn: $state.showInNotch)
            settingRow("Open at login", isOn: Binding(
                get: { launchAtLogin },
                set: { on in
                    do {
                        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch {}
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            ))
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Calibration")
                    Text("Match it to your Apple Watch")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "%+.0f dB", meter.calibration))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Stepper("", value: $meter.calibration, in: -30...30, step: 1)
                    .labelsHidden()
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    /// A label on the left and its switch lined up on the right edge.
    private func settingRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden()
        }
    }

    private var footer: some View {
        HStack {
            Button(meter.isRunning ? "Pause" : "Resume", action: onPauseToggle)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(.borderless)
    }
}
