import AwakenCore
import SwiftUI
import WidgetKit

struct AwakenWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot

    static let example = AwakenWidgetEntry(date: .now, snapshot: .sample)
}

struct AwakenWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> AwakenWidgetEntry { .example }

    func getSnapshot(in context: Context, completion: @escaping (AwakenWidgetEntry) -> Void) {
        completion(context.isPreview ? .example : AwakenWidgetEntry(date: .now, snapshot: latest()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AwakenWidgetEntry>) -> Void) {
        let snapshot = latest()
        let schedule = WidgetTimeline(snapshot: snapshot, now: .now)
        let entries = schedule.dates.map { AwakenWidgetEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(schedule.refreshDate)))
    }

    private func latest() -> WidgetSnapshot {
        WidgetSnapshotStore.read() ?? WidgetSnapshot(nights: [])
    }
}

private struct AwakenWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AwakenWidgetEntry

    var body: some View {
        WidgetContent(snapshot: entry.snapshot, date: entry.date, family: family)
            .containerBackground(for: .widget) { WidgetBackdrop() }
            .widgetURL(URL(string: family == .systemSmall ? "awaken://home" : "awaken://schedule"))
    }
}

@main
struct AwakenWidgets: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AwakenRhythm", provider: AwakenWidgetProvider()) { entry in
            AwakenWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Awaken")
        .description("Check your sleep debt and see how your energy is likely to change today.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#Preview(as: .systemSmall) {
    AwakenWidgets()
} timeline: {
    AwakenWidgetEntry.example
}

#Preview(as: .systemMedium) {
    AwakenWidgets()
} timeline: {
    AwakenWidgetEntry.example
}

#Preview(as: .systemLarge) {
    AwakenWidgets()
} timeline: {
    AwakenWidgetEntry.example
}
