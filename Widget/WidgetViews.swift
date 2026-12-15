import Charts
import SwiftUI
import WidgetKit

/// What one widget redraw shows.
struct DecibelEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?

    enum Status { case live, paused, stale, notStarted }

    /// Live only while the app is listening and the reading is fresh.
    var status: Status {
        guard let s = snapshot else { return .notStarted }
        if !s.isListening { return .paused }
        if date.timeIntervalSince(s.updated) > 60 { return .stale }
        return .live
    }

    var level: Double { snapshot?.level ?? 0 }
    var isLive: Bool { status == .live }
    var tint: Color { isLive ? Palette.color(for: level) : Color.white.opacity(0.45) }

    var zoneTitle: String {
        switch status {
        case .live: return Loudness(level).title
        case .paused: return "Paused"
        case .stale: return "Not updating"
        case .notStarted: return "Decibel"
        }
    }

    var detail: String {
        switch status {
        case .live: return Loudness(level).detail
        case .paused: return "Resume listening from the menu bar."
        case .stale: return "Open Decibel to keep this updating."
        case .notStarted: return "Open Decibel to start listening."
        }
    }

    static let sample: DecibelEntry = {
        let now = Date()
        let minutes = (0..<60).map { i -> WidgetSnapshot.Minute in
            let t = Double(i)
            let db = 42 + 9 * sin(t / 6) + 6 * sin(t / 2.3) + (i > 40 && i < 47 ? 24 : 0)
            return .init(date: now.addingTimeInterval(Double(i - 60) * 60), db: db)
        }
        return DecibelEntry(date: now, snapshot: WidgetSnapshot(
            updated: now, isListening: true, level: 48, todayAverage: 54, todayPeak: 78,
            lastHour: minutes))
    }()
}

// MARK: - Pieces

/// The widget's background: near-black with a soft glow in the current zone's colour.
struct WidgetGlow: View {
    let tint: Color
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.13), Color(white: 0.07)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [tint.opacity(0.30), tint.opacity(0)],
                           center: .topLeading, startRadius: 0, endRadius: 220)
        }
    }
}

/// The five level bars from the notch, a little larger.
struct WidgetBars: View {
    let db: Double
    let live: Bool
    private let steps: [Double] = [35, 50, 65, 80, 90]

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(steps.indices, id: \.self) { i in
                Capsule()
                    .fill(live && db >= steps[i] ? Palette.color(for: db) : Color.white.opacity(0.16))
                    .frame(width: 4, height: 6 + CGFloat(i) * 3)
            }
        }
    }
}

struct Reading: View {
    let entry: DecibelEntry
    var size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            if entry.isLive {
                Text("\(Int(entry.level.rounded()))")
                    .font(.system(size: size, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.6)
                Text("dB")
                    .font(.system(size: size * 0.34, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            } else {
                Text("Off")
                    .font(.system(size: size, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.35))
                    .minimumScaleFactor(0.6)
            }
        }
        .lineLimit(1)
    }
}

/// Today's average and peak, side by side.
struct TodayStats: View {
    let entry: DecibelEntry
    var compact = false

    var body: some View {
        let s = entry.snapshot
        let avg = s.map { "\(Int($0.todayAverage.rounded()))" } ?? "–"
        let peak = s.map { "\(Int($0.todayPeak.rounded()))" } ?? "–"
        if compact {
            Text("Avg \(avg)  ·  Peak \(peak)")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
        } else {
            HStack(spacing: 18) {
                stat("Today's average", avg)
                stat("Today's peak", peak)
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text("\(value) dB")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9))
        }
    }
}

/// One bar per minute for the last hour, each coloured by how loud that minute was.
struct HourChart: View {
    let entry: DecibelEntry
    var showGuide = true

    var body: some View {
        let minutes = entry.snapshot?.lastHour ?? []
        let end = entry.snapshot?.updated ?? entry.date
        if minutes.isEmpty {
            ZStack {
                Capsule().fill(Color.white.opacity(0.08)).frame(height: 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                Text("Chart fills in soon")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.4))
            }
        } else {
            Chart {
                ForEach(minutes, id: \.date) { m in
                    BarMark(x: .value("Time", m.date, unit: .minute),
                            yStart: .value("Floor", 20),
                            yEnd: .value("dB", min(max(m.db, 21), 100)))
                        .foregroundStyle(Palette.color(for: m.db).opacity(entry.isLive ? 0.9 : 0.35))
                        .cornerRadius(1.5)
                }
                if showGuide {
                    RuleMark(y: .value("Loud", 80))
                        .foregroundStyle(Palette.loud.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .chartXScale(domain: end.addingTimeInterval(-3600)...end)
            .chartYScale(domain: 20...100)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartLegend(.hidden)
        }
    }
}

// MARK: - Sizes

struct SmallWidget: View {
    let entry: DecibelEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                WidgetBars(db: entry.level, live: entry.isLive)
                Spacer()
                Text(entry.zoneTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(entry.tint)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Reading(entry: entry, size: 46)
            HourChart(entry: entry, showGuide: false)
                .frame(height: 24)
                .padding(.top, 2)
            TodayStats(entry: entry, compact: true)
                .padding(.top, 6)
        }
    }
}

struct MediumWidget: View {
    let entry: DecibelEntry
    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    WidgetBars(db: entry.level, live: entry.isLive)
                    Text(entry.zoneTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(entry.tint)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                Reading(entry: entry, size: 50)
                Text(entry.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 128, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text("Last hour")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                HourChart(entry: entry)
                TodayStats(entry: entry)
            }
        }
    }
}

struct LargeWidget: View {
    let entry: DecibelEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                WidgetBars(db: entry.level, live: entry.isLive)
                Spacer()
                Text(entry.zoneTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(entry.tint)
            }
            Reading(entry: entry, size: 72)
                .padding(.top, 10)
            Text(entry.detail)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(2)
            Text("Last hour")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.top, 22)
                .padding(.bottom, 6)
            HourChart(entry: entry)
                .frame(maxHeight: .infinity)
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                .padding(.vertical, 12)
            TodayStats(entry: entry)
        }
    }
}

struct DecibelWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DecibelEntry

    var body: some View {
        Group {
            switch family {
            case .systemMedium: MediumWidget(entry: entry)
            case .systemLarge: LargeWidget(entry: entry)
            default: SmallWidget(entry: entry)
            }
        }
        .containerBackground(for: .widget) { WidgetGlow(tint: entry.tint) }
    }
}
