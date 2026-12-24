import BetterLifeKit
import Charts
import SwiftUI

enum TrendPeriod: Int, CaseIterable, Identifiable {
    case week = 7, month = 30, halfYear = 182, year = 365
    var id: Int { rawValue }

    var title: String {
        switch self {
        case .week: "Semaine"
        case .month: "Mois"
        case .halfYear: "6 mois"
        case .year: "1 an"
        }
    }

    /// Au-delà d'un mois, un point par semaine.
    var isWeekly: Bool { rawValue > 30 }

    var domain: ClosedRange<Date> {
        let calendar = Calendar.betterLife
        return calendar.day(1 - rawValue, from: .now)...calendar.day(1, from: .now)
    }
}

struct AnalyticsView: View {
    @Environment(AppModel.self) private var model
    @State private var period = TrendPeriod.week

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    DemoBadge()
                    Picker("Période", selection: $period) { ForEach(TrendPeriod.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                    if period.isWeekly {
                        Text("Un point par semaine : la moyenne de ses jours.").font(.footnote).foregroundStyle(.secondary)
                    }
                    NavigationLink { InsightsView() } label: {
                        Card {
                            HStack {
                                TileTitle("Ce que tes données racontent", symbol: "lightbulb.fill", color: Theme.habits)
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                            }
                            Text(model.insights.first?.title ?? "Pas encore de lien net entre tes journées.")
                                .font(.subheadline).multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(PressableStyle())
                    NavigationLink { CorrelationView() } label: { shortcut("Corrélations", "chart.dots.scatter", Theme.mind) }.buttonStyle(PressableStyle())
                    ForEach(Metric.allCases) { MetricCard(metric: $0, points: points($0), period: period) }
                }
                .padding(.horizontal).padding(.bottom)
            }
            .background { ScreenGlow(color: Theme.sleep) }
            .navigationTitle("Analyses")
            .refreshable { await model.refresh() }
        }
    }

    private func shortcut(_ title: String, _ symbol: String, _ color: Color) -> some View {
        Card {
            HStack {
                TileTitle(title, symbol: symbol, color: color)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
    }

    private func points(_ metric: Metric) -> [TrendPoint] {
        let scores = model.scoreByDay
        return model.metrics.suffix(period.rawValue).compactMap { day in
            metric.value(day, score: scores[day.day]).map { TrendPoint(day: day.day, value: $0) }
        }
    }
}

extension Metric {
    var color: Color {
        switch self {
        case .score, .workouts: Theme.load
        case .sleep: Theme.sleep
        case .hrv, .restingHR: Theme.recovery
        case .mood, .mindful, .energy: Theme.mind
        case .water: Theme.water
        case .habits: Theme.habits
        case .steps, .vo2max: Theme.load
        case .weight: Theme.sleep
        }
    }

    /// `nil` : ni bon ni mauvais en soi.
    func isGood(_ change: Double) -> Bool? {
        switch self {
        case .restingHR: change < 0
        case .energy, .weight: nil
        default: change > 0
        }
    }
}

struct MetricCard: View {
    let metric: Metric
    /// Un point par jour.
    let points: [TrendPoint]
    let period: TrendPeriod

    private var hasData: Bool { points.contains { !metric.isCumulative || $0.value > 0 } }

    var body: some View {
        Card {
            TileTitle(metric.title, symbol: metric.symbol, color: metric.color)
            if hasData, let mean = points.map(\.value).mean {
                HStack(alignment: .firstTextBaseline) {
                    Text(metric.format(mean)).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit()
                    Text("en moyenne").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    if period != .week, let change = Trend.change(points) { ChangeLabel(change: change, isGood: metric.isGood(change)) }
                }
                chart.frame(height: 150)
            } else {
                Text(emptyText).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var emptyText: String {
        switch metric {
        case .vo2max: "Rien sur cette période. La montre l'estime quand tu marches ou cours dehors, au moins 20 minutes."
        case .weight: "Rien sur cette période. Note ton poids dans l'app Santé, ou utilise une balance connectée."
        default: "Pas de données sur cette période."
        }
    }

    private var chart: some View {
        let unit: Calendar.Component = period.isWeekly ? .weekOfYear : .day
        let shown = period.isWeekly ? Trend.weekly(points) : points
        // La zone colorée part du bas du graphique, pas de zéro : les mesures varient peu.
        let low = shown.map(\.value).min() ?? 0, high = shown.map(\.value).max() ?? 1
        let margin = max((high - low) * 0.15, 0.5)
        return Chart(shown) { point in
            if metric.isCumulative {
                BarMark(x: .value("Jour", point.day, unit: unit), y: .value(metric.title, point.value))
                    .foregroundStyle(metric.color.gradient).cornerRadius(4)
            } else {
                AreaMark(x: .value("Jour", point.day, unit: unit), yStart: .value("Bas", low - margin), yEnd: .value(metric.title, point.value))
                    .foregroundStyle(LinearGradient(colors: [metric.color.opacity(0.35), metric.color.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Jour", point.day, unit: unit), y: .value(metric.title, point.value))
                    .foregroundStyle(metric.color).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round)).interpolationMethod(.monotone)
                if period == .week || shown.count == 1 {
                    PointMark(x: .value("Jour", point.day, unit: unit), y: .value(metric.title, point.value)).foregroundStyle(metric.color).symbolSize(36)
                }
            }
        }
        .chartXScale(domain: period.domain)
        .chartYScale(domain: metric.isCumulative ? 0...max(high * 1.1, 0.1) : (low - margin)...(high + margin))
        .chartXAxis {
            switch period {
            case .week: AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true) }
            case .month: AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.abbreviated)) }
            case .halfYear: AxisMarks(values: .stride(by: .month)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) }
            case .year: AxisMarks(values: .stride(by: .month, count: 2)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated)) }
            }
        }
        .accessibilityLabel("\(metric.title), \(period.title)")
    }
}
