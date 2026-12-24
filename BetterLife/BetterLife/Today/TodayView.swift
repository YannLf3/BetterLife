import BetterLifeKit
import Charts
import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WeeklyReport.weekStart, order: .reverse) private var reports: [WeeklyReport]

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    DemoBadge()
                    if let score = model.today {
                        ScoreRing(score: score, lineWidth: 18).frame(width: 210, height: 210).padding(.top, 8)
                        Text(score.explanation).font(.headline).multilineTextAlignment(.center).padding(.horizontal)
                        if score.status == .noData { noDataHelp } else { subscores(score) }
                        trend
                    } else if model.hasLoaded {
                        noDataHelp
                    } else {
                        ProgressView("Lecture de Santé…").padding(60)
                    }
                    waterCard
                    reportCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Aujourd'hui")
            .refreshable { await model.refresh() }
            .navigationDestination(isPresented: $model.showScoreDetail) { ScoreDetailView() }
            .toolbar {
                NavigationLink { BadgesView() } label: { Label("Badges et niveau", systemImage: "trophy") }
            }
        }
    }

    private func subscores(_ score: DayScore) -> some View {
        Button { model.showScoreDetail = true } label: {
            Card {
                ForEach(SubscoreKind.allCases) { SubscoreRow(kind: $0, score: score) }
                HStack {
                    Text("Voir le détail").font(.subheadline.weight(.medium))
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote)
                }
                .foregroundStyle(.tint)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scoreDetail")
    }

    private var noDataHelp: some View {
        ContentUnavailableView("Pas encore de données", systemImage: "heart.text.square", description: Text(
            "Porte ta montre, y compris la nuit. Si Santé contient déjà des données, vérifie l'accès : Réglages > Apps > Santé > Accès aux données > BetterLife."))
    }

    @ViewBuilder private var trend: some View {
        let points = model.scores.suffix(7).filter { $0.total != nil }
        if points.count >= 2 {
            Card {
                Text("7 derniers jours").font(.headline)
                Chart(points) { score in
                    LineMark(x: .value("Jour", score.day, unit: .day), y: .value("Score", score.total ?? 0))
                    PointMark(x: .value("Jour", score.day, unit: .day), y: .value("Score", score.total ?? 0))
                }
                .chartYScale(domain: 0...100)
                .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true) } }
                .frame(height: 120)
            }
        }
    }

    private var waterCard: some View { Card { WaterRow() } }

    @ViewBuilder private var reportCard: some View {
        let text = model.settings.demoMode ? model.demoReport : reports.first?.text
        if let text {
            NavigationLink { ReportsView() } label: {
                Card {
                    Label("Bilan de la semaine", systemImage: "text.document").font(.headline)
                    Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(3).multilineTextAlignment(.leading)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

struct SubscoreRow: View {
    let kind: SubscoreKind
    let score: DayScore

    var body: some View {
        let value = score.subscores[kind]
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label { Text(kind.title) } icon: { Image(systemName: kind.symbol).foregroundStyle(kind.color) }
                Spacer()
                Text(value.map { "\(Int($0.rounded()))" } ?? "–").font(.headline.monospacedDigit())
            }
            ProgressView(value: value ?? 0, total: 100).tint(kind.color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(value.map { "\(Int($0.rounded())) sur 100" } ?? "Pas de données")
    }
}

struct WaterRow: View {
    @Environment(AppModel.self) private var model
    @State private var tapCount = 0

    var body: some View {
        let goal = model.settings.waterGoalLiters
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label { Text("Eau") } icon: { Image(systemName: "drop.fill").foregroundStyle(.cyan) }.font(.headline)
                ProgressView(value: min(model.waterToday, goal), total: goal).tint(.cyan)
                Text("\(model.waterToday.french(2)) L sur \(goal.french(2)) L").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Button("+25 cl") {
                tapCount += 1
                Task { await model.addWater(0.25) }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel("Ajouter 25 centilitres d'eau")
            .accessibilityIdentifier("addWater")
        }
        .sensoryFeedback(.success, trigger: tapCount)
    }
}
