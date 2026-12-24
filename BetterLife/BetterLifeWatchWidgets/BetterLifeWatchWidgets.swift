import BetterLifeKit
import SwiftUI
import WidgetKit

struct ScoreEntry: TimelineEntry {
    let date: Date
    let snapshot: ScoreSnapshot?
}

struct ScoreProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScoreEntry { ScoreEntry(date: .now, snapshot: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping (ScoreEntry) -> Void) {
        completion(ScoreEntry(date: .now, snapshot: context.isPreview ? .placeholder : load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScoreEntry>) -> Void) {
        let snapshot = load()
        // Seconde entrée à minuit : le score passe alors en « Hier ».
        let midnight = Calendar.betterLife.day(1, from: .now)
        completion(Timeline(entries: [ScoreEntry(date: .now, snapshot: snapshot), ScoreEntry(date: midnight, snapshot: snapshot)], policy: .atEnd))
    }

    private func load() -> ScoreSnapshot? { SharedStore.load(ScoreSnapshot.self, from: .snapshot) }
}

private struct ScoreWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScoreEntry

    var body: some View {
        Group {
            if family == .accessoryRectangular {
                RectangularScoreView(snapshot: entry.snapshot, date: entry.date)
            } else {
                CircularScoreView(snapshot: entry.snapshot, date: entry.date)
            }
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(URL(string: "betterlife://score"))
    }
}

struct ScoreComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScoreComplication", provider: ScoreProvider()) { ScoreWidgetView(entry: $0) }
            .configurationDisplayName("Score de forme")
            .description("Ton score du jour, toujours visible sur le cadran.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}
