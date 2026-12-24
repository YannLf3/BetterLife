import BetterLifeKit
import Charts
import SwiftUI

struct AnalyticsView: View {
    @Environment(AppModel.self) private var model
    @State private var days = 7

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    DemoBadge()
                    Picker("Période", selection: $days) {
                        Text("Semaine").tag(7)
                        Text("Mois").tag(30)
                    }
                    .pickerStyle(.segmented)
                    NavigationLink { CorrelationView() } label: {
                        Card {
                            HStack {
                                Label("Corrélations", systemImage: "chart.dots.scatter").font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    ForEach(Metric.allCases) { MetricCard(metric: $0, points: points($0), days: days) }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Analyses")
            .refreshable { await model.refresh() }
        }
    }

    private func points(_ metric: Metric) -> [MetricPoint] {
        let scores = model.scoreByDay
        return model.metrics.suffix(days).compactMap { day in
            metric.value(day, score: scores[day.day]).map { MetricPoint(day: day.day, value: $0) }
        }
    }
}

struct MetricPoint: Identifiable {
    let day: Date
    let value: Double
    var id: Date { day }
}

extension Metric {
    var color: Color {
        switch self {
        case .score: .green
        case .sleep: .indigo
        case .hrv: .pink
        case .restingHR: .red
        case .mood, .mindful: .teal
        case .workouts, .energy: .orange
        case .water: .cyan
        case .habits: .purple
        }
    }
}

struct MetricCard: View {
    let metric: Metric
    let points: [MetricPoint]
    let days: Int

    private var hasData: Bool { points.contains { !metric.isCumulative || $0.value > 0 } }

    private var domain: ClosedRange<Date> {
        let calendar = Calendar.betterLife
        return calendar.day(1 - days, from: .now)...calendar.day(1, from: .now)
    }

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Label { Text(metric.title) } icon: { Image(systemName: metric.symbol).foregroundStyle(metric.color) }.font(.headline)
                Spacer()
                if hasData, let mean = points.map(\.value).mean {
                    Text("moy. \(metric.format(mean))").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if hasData {
                chart.frame(height: 150)
            } else {
                Text("Pas de données sur cette période.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var chart: some View {
        Chart(points) { point in
            if metric.isCumulative {
                BarMark(x: .value("Jour", point.day, unit: .day), y: .value(metric.title, point.value))
                    .foregroundStyle(metric.color)
            } else {
                LineMark(x: .value("Jour", point.day, unit: .day), y: .value(metric.title, point.value))
                    .foregroundStyle(metric.color)
                PointMark(x: .value("Jour", point.day, unit: .day), y: .value(metric.title, point.value))
                    .foregroundStyle(metric.color)
                    .symbolSize(days > 7 ? 12 : 36)
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: .automatic(includesZero: metric.isCumulative))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: days > 7 ? 7 : 1)) { _ in
                AxisGridLine()
                AxisValueLabel(format: days > 7 ? .dateTime.day().month(.abbreviated) : .dateTime.weekday(.narrow), centered: days <= 7)
            }
        }
        .accessibilityLabel("\(metric.title), \(days) jours")
    }
}
