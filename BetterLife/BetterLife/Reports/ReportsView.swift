import BetterLifeKit
import Charts
import SwiftData
import SwiftUI

struct ReportsView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WeeklyReport.weekStart, order: .reverse) private var reports: [WeeklyReport]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                if model.settings.demoMode, let text = model.demoReport {
                    DemoBadge()
                    let calendar = Calendar.betterLife
                    ReportCard(recap: model.recap(weekStart: calendar.day(-7, from: calendar.startOfWeek(for: .now))), text: text, footer: "Bilan calculé par règles.")
                }
                ForEach(reports) { report in
                    ReportCard(recap: model.settings.demoMode ? nil : model.recap(weekStart: report.weekStart), weekStart: report.weekStart, text: report.text,
                               footer: report.isAI ? "Rédigé sur ton iPhone par Apple Intelligence. Peut contenir des erreurs." : "Bilan calculé par règles.")
                }
            }
            .padding(.horizontal).padding(.bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ScreenGlow(color: Theme.mind) }
        .overlay {
            if reports.isEmpty, !model.settings.demoMode {
                ContentUnavailableView("Pas encore de bilan", systemImage: "text.document",
                                       description: Text("Le premier arrive lundi, à l'ouverture de l'app."))
            }
        }
        .navigationTitle("Bilans")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ReportCard: View {
    @Environment(AppModel.self) private var model
    let recap: WeeklyRecap?
    var weekStart: Date?
    let text: String
    let footer: String

    var body: some View {
        Card {
            let start = weekStart ?? recap?.weekStart ?? .now
            Text("Semaine du \(start.formatted(.dateTime.day().month(.wide).year().locale(.french)))").font(.system(.headline, design: .rounded))
            // Une semaine trop ancienne n'a plus ses mesures en mémoire : le texte suffit.
            if let recap, recap.hasData {
                chart(start)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                    ForEach([Metric.score, .sleep, .mood, .water]) { figure($0, recap) }
                    Stat(title: "Séances", value: "\(recap.workoutCount) / \(recap.workoutGoal)", color: Theme.load)
                    if let best = recap.bestDay {
                        Stat(title: "Meilleur jour", value: best.formatted(.dateTime.weekday(.wide).locale(.french)).capitalized)
                    }
                }
                Divider()
            }
            Text(text).textSelection(.enabled)
            Text(footer).font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func figure(_ metric: Metric, _ recap: WeeklyRecap) -> some View {
        if let value = recap[metric].current {
            VStack(alignment: .leading, spacing: 2) {
                Stat(title: metric.title, value: metric.format(value), color: metric.color)
                if let change = recap[metric].change { ChangeLabel(change: change, isGood: metric.isGood(change)) }
            }
        }
    }

    private func chart(_ start: Date) -> some View {
        let calendar = Calendar.betterLife
        let days = (0..<7).map { calendar.day($0, from: start) }
        let scores = model.scoreByDay
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(days, id: \.self) { day in
                let total = scores[day]?.total
                VStack(spacing: 4) {
                    Text(total.map { $0.french() } ?? "–").font(.caption2.weight(.semibold)).monospacedDigit()
                    RoundedRectangle(cornerRadius: 7)
                        .fill(total == nil ? AnyShapeStyle(.white.opacity(0.1)) : AnyShapeStyle(DayScore.color(for: total).gradient))
                        .frame(height: max(6, 80 * (total ?? 0) / 100))
                    Text(day.formatted(.dateTime.weekday(.narrow).locale(.french))).font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).locale(.french)))
                .accessibilityValue(total.map { "score \($0.french())" } ?? "pas de score")
            }
        }
        .frame(height: 116, alignment: .bottom)
    }
}
