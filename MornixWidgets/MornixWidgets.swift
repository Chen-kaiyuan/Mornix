import SwiftUI
import WidgetKit

// M0 placeholder. M2 replaces this with the Live Activity used for
// AlarmKit countdown / snooze (AGENT-GUIDE §2 decision 2).

struct MornixPlaceholderEntry: TimelineEntry {
    let date: Date
}

struct MornixPlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> MornixPlaceholderEntry {
        MornixPlaceholderEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (MornixPlaceholderEntry) -> Void) {
        completion(MornixPlaceholderEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MornixPlaceholderEntry>) -> Void) {
        completion(Timeline(entries: [MornixPlaceholderEntry(date: .now)], policy: .never))
    }
}

struct MornixPlaceholderWidgetView: View {
    var entry: MornixPlaceholderProvider.Entry

    var body: some View {
        Text("Mornix")
            .mxType("title-sheet")
            .containerBackground(Color.mxNight, for: .widget)
    }
}

@main
struct MornixWidgetBundle: WidgetBundle {
    var body: some Widget {
        MornixPlaceholderWidget()
    }
}

struct MornixPlaceholderWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MornixPlaceholder", provider: MornixPlaceholderProvider()) { entry in
            MornixPlaceholderWidgetView(entry: entry)
        }
        .configurationDisplayName("Mornix")
        .supportedFamilies([.systemSmall])
    }
}
