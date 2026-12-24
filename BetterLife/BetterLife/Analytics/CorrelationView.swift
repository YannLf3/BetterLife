import BetterLifeKit
import Charts
import SwiftUI

struct CorrelationView: View {
    @Environment(AppModel.self) private var model
    @State private var first = Metric.sleep
    @State private var second = Metric.mood

    private struct Pair: Identifiable {
        let id: Date
        let x: Double
        let y: Double
    }

    private var pairs: [Pair] {
        let scores = model.scoreByDay
        return model.metrics.compactMap { day in
            guard let x = first.value(day, score: scores[day.day]), let y = second.value(day, score: scores[day.day]) else { return nil }
            return Pair(id: day.day, x: x, y: y)
        }
    }

    var body: some View {
        let pairs = pairs
        ThemedList {
            Section {
                Picker("Comparer", selection: $first) { options }
                Picker("Avec", selection: $second) { options }
                DemoBadge()
            }
            Section {
                if first == second {
                    Text("Choisis deux mesures différentes.")
                } else if let correlation = Correlation(pairs.map { (x: $0.x, y: $0.y) }) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(correlation.sentence).font(.headline)
                        Text("r = \(correlation.coefficient.french(2)) sur \(correlation.count) jours").foregroundStyle(.secondary)
                    }
                    Chart(pairs) { PointMark(x: .value(first.title, $0.x), y: .value(second.title, $0.y)).foregroundStyle(second.color).opacity(0.8) }
                        .chartXScale(domain: .automatic(includesZero: false))
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxisLabel("\(first.title) (\(first.unit))")
                        .chartYAxisLabel("\(second.title) (\(second.unit))")
                        .frame(height: 260)
                        .padding(.vertical, 8)
                } else if pairs.count < Correlation.minimumDays {
                    ContentUnavailableView("Pas assez de données", systemImage: "chart.dots.scatter",
                                           description: Text("\(pairs.count) jours communs sur \(Correlation.minimumDays) nécessaires."))
                } else {
                    Text("Une des deux mesures ne varie pas : corrélation impossible à calculer.")
                }
            } footer: {
                Text("Une corrélation ne prouve pas que l'un cause l'autre.")
            }
        }
        .navigationTitle("Corrélations")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var options: some View { ForEach(Metric.allCases) { Text($0.title).tag($0) } }
}
