import SwiftUI
import WidgetKit

/// Reads the snapshot the app saves. The app asks for a redraw whenever it saves one.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DecibelEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (DecibelEntry) -> Void) {
        // The widget gallery shows a sample until the app has saved real readings.
        let snapshot = WidgetSnapshot.load()
        completion(context.isPreview && snapshot == nil ? .sample : DecibelEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DecibelEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshot.load()
        var entries = [DecibelEntry(date: now, snapshot: snapshot)]
        // If no new reading arrives (say the app quit), switch to "Not updating" after a minute.
        if let s = snapshot, s.isListening {
            let staleAt = s.updated.addingTimeInterval(61)
            if staleAt > now { entries.append(DecibelEntry(date: staleAt, snapshot: s)) }
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

@main
struct DecibelWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DecibelWidget", provider: Provider()) { entry in
            DecibelWidgetView(entry: entry)
        }
        .configurationDisplayName("Decibel")
        .description("How loud it is around you, with the last hour and today's average and peak.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
