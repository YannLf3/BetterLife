import BetterLifeKit
import SwiftUI

/// Conclusions personnelles, en phrases.
struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TilePage(glow: Theme.habits) {
            DemoBadge()
            if model.insights.isEmpty {
                ContentUnavailableView("Rien de net pour l'instant", systemImage: "lightbulb", description: Text(
                    "Il faut au moins 12 jours de chaque côté, par exemple 12 jours avec sport et 12 sans, et une vraie différence. Note ton humeur le plus souvent possible."))
            }
            ForEach(model.insights) { InsightCard(insight: $0) }
            Text("Calculé sur tes 180 derniers jours. Deux choses qui vont ensemble ne prouvent pas que l'une cause l'autre.")
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Ce que tes données racontent")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct InsightCard: View {
    let insight: Insight

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: insight.isGood ? "arrow.up.heart.fill" : "exclamationmark.circle.fill")
                    .font(.title2).foregroundStyle(insight.isGood ? Theme.load : Theme.mind)
                Text(insight.title).font(.system(.headline, design: .rounded)).fixedSize(horizontal: false, vertical: true)
            }
            bar("Ces jours-là", insight.with, insight.daysWith, insight.outcome.color)
            bar("Les autres jours", insight.without, insight.daysWithout, Color(white: 0.55))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(insight.title)
        .accessibilityValue("\(insight.outcome.title) : \(insight.outcome.format(insight.with)) ces jours-là, \(insight.outcome.format(insight.without)) les autres jours")
    }

    private func bar(_ title: String, _ value: Double, _ days: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(title) (\(days)) : \(insight.outcome.format(value))").font(.subheadline).foregroundStyle(.secondary)
            GeometryReader { Capsule().fill(color.gradient).frame(width: $0.size.width * max(0.03, value / max(insight.with, insight.without, 0.01))) }.frame(height: 8)
        }
    }
}
