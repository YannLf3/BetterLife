import AppIntents
import BetterLifeKit
import SwiftUI
import WidgetKit

/// Ajoute un verre sans ouvrir l'app. L'app l'écrit dans Santé à son prochain réveil.
struct AddGlassIntent: AppIntent {
    static let title: LocalizedStringResource = "Ajouter un verre d'eau au widget"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let snapshot = SharedStore.load(WaterSnapshot.self, from: .water)
        // En démo, ou avant la première ouverture de l'app, rien ne doit finir dans Santé.
        if let snapshot, !snapshot.isDemo { try PendingWater.add(.init(liters: 0.25)) }
        return .result()
    }
}

struct WaterEntry: TimelineEntry {
    let date: Date
    var liters = 1.25
    var goal = 2.0
    var isDemo = false
    var isReady = true
}

struct WaterProvider: TimelineProvider {
    func placeholder(in context: Context) -> WaterEntry { WaterEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (WaterEntry) -> Void) { completion(context.isPreview ? WaterEntry(date: .now) : entry(at: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaterEntry>) -> Void) {
        // À minuit, le compteur repart de zéro.
        completion(Timeline(entries: [entry(at: .now), entry(at: Calendar.betterLife.day(1, from: .now))], policy: .atEnd))
    }

    private func entry(at date: Date) -> WaterEntry {
        let snapshot = SharedStore.load(WaterSnapshot.self, from: .water)
        return WaterEntry(date: date, liters: PendingWater.total(snapshot: snapshot, now: date), goal: max(0.1, snapshot?.goal ?? 2),
                          isDemo: snapshot?.isDemo ?? false, isReady: snapshot != nil)
    }
}

private struct WaterWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WaterEntry

    var body: some View {
        if family == .accessoryCircular {
            Button(intent: AddGlassIntent()) {
                Gauge(value: min(entry.liters, entry.goal), in: 0...entry.goal) { Image(systemName: "drop.fill") } currentValueLabel: { Text(entry.liters.french(1)) }
                    .gaugeStyle(.accessoryCircular)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Eau : \(entry.liters.french(2)) litres sur \(entry.goal.french(2)). Ajouter un verre")
            .containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(entry.isDemo ? "DÉMO" : "Eau", systemImage: "drop.fill").font(.system(.subheadline, design: .rounded, weight: .bold)).foregroundStyle(Theme.water)
                if entry.isReady {
                    Text("\(entry.liters.french(2)) L").font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(.white).contentTransition(.numericText())
                    ProgressView(value: min(entry.liters, entry.goal), total: entry.goal).tint(Theme.water)
                    Spacer(minLength: 0)
                    Button(intent: AddGlassIntent()) { Label("25 cl", systemImage: "plus").font(.system(.subheadline, design: .rounded, weight: .bold)).frame(maxWidth: .infinity) }
                        .tint(Theme.water).accessibilityLabel("Ajouter 25 centilitres d'eau")
                } else {
                    Text("Ouvre BetterLife une première fois.").font(.footnote).foregroundStyle(.white)
                }
            }
            .containerBackground(Theme.background, for: .widget)
        }
    }
}

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WaterWidget", provider: WaterProvider()) { WaterWidgetView(entry: $0) }
            .configurationDisplayName("Eau")
            .description("Ajoute un verre d'eau en un geste.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}
