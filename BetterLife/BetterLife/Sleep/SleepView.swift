import BetterLifeKit
import Charts
import SwiftUI

extension SleepStage {
    var color: Color {
        switch self {
        case .awake: Theme.recovery
        case .rem: Theme.water
        case .core: Theme.sleep
        case .deep: Theme.sleep.mix(with: .blue, by: 0.7)
        }
    }
}

struct SleepView: View {
    @Environment(AppModel.self) private var model
    /// 0 = la nuit dernière, 1 = celle d'avant…
    @State private var offset = 0
    @State private var segments: [SleepSegment] = []

    private var day: DayMetrics? {
        let index = model.metrics.count - 1 - offset
        return model.metrics.indices.contains(index) ? model.metrics[index] : nil
    }

    var body: some View {
        TilePage(glow: Theme.sleep) {
            DemoBadge()
            nightPicker
            if let day, let hours = day.sleepHours { night(day, hours: hours) } else {
                Card { Text("Pas de sommeil mesuré cette nuit-là. Porte ta montre la nuit.").foregroundStyle(.secondary) }
            }
            history
        }
        .navigationTitle("Sommeil")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: day?.day) {
            guard let day else { return }
            let loaded = await model.sleepSegments(for: day)
            if !Task.isCancelled { segments = loaded }
        }
    }

    private var nightPicker: some View {
        HStack {
            Button("Nuit précédente", systemImage: "chevron.left") { offset += 1 }.disabled(offset >= min(29, model.metrics.count - 1))
            Spacer()
            Text(offset == 0 ? "Cette nuit" : (day?.day ?? .now).formatted(.dateTime.weekday(.wide).day().month().locale(.french)).capitalized)
                .font(.system(.headline, design: .rounded))
            Spacer()
            Button("Nuit suivante", systemImage: "chevron.right") { offset -= 1 }.disabled(offset == 0)
        }
        .labelStyle(.iconOnly)
        .font(.title3.weight(.semibold))
        .padding(.vertical, 6)
    }

    private func night(_ day: DayMetrics, hours: Double) -> some View {
        Card {
            Text(hours.hoursText).font(.system(size: 46, weight: .bold, design: .rounded))
            let gap = hours - model.settings.sleepGoalHours
            Text(abs(gap) < 0.1 ? "Pile ton objectif" : "\(abs(gap).hoursText) \(gap > 0 ? "au-dessus" : "sous") ton objectif").font(.subheadline).foregroundStyle(.secondary)
            if !segments.isEmpty { hypnogram }
            HStack {
                Stat(title: "Coucher", value: clock(day.bedtimeMinutes))
                Stat(title: "Lever", value: clock(day.wakeMinutes))
            }
            let stages: [(SleepStage, Double?)] = [(.awake, day.awakeHours), (.rem, day.remHours), (.core, day.coreHours), (.deep, day.deepHours)]
            if stages.contains(where: { $0.1 != nil }) {
                Divider()
                ForEach(stages, id: \.0) { stage, value in
                    HStack {
                        Circle().fill(stage.color.gradient).frame(width: 12, height: 12)
                        Text(stage.title)
                        Spacer()
                        Text(value?.hoursText ?? "–").monospacedDigit()
                        if stage != .awake, let value { Text("\((value / hours * 100).french()) %").foregroundStyle(.secondary).monospacedDigit().frame(width: 52, alignment: .trailing) }
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text("Les phases de sommeil ne sont mesurées que par la montre.").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var hypnogram: some View {
        let order: [SleepStage] = [.awake, .rem, .core, .deep]
        return Chart(segments) { segment in
            BarMark(xStart: .value("Début", segment.interval.start), xEnd: .value("Fin", segment.interval.end),
                    y: .value("Phase", segment.stage.title), height: 18)
                .foregroundStyle(segment.stage.color.gradient).cornerRadius(5)
        }
        .chartYScale(domain: order.map(\.title))
        .chartYAxis(.hidden) // la légende est la liste juste dessous, dans le même ordre
        .chartXAxis { AxisMarks(values: .stride(by: .hour, count: 2)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.hour().locale(.french)) } }
        .frame(height: 150)
        .accessibilityLabel("Phases de la nuit")
    }

    private var history: some View {
        let days = Array(model.metrics.suffix(14))
        let nights = days.compactMap(\.sleepHours)
        return Card {
            TileTitle("14 dernières nuits", symbol: "bed.double.fill", color: Theme.sleep)
            if nights.isEmpty {
                Text("Pas encore de données.").foregroundStyle(.secondary)
            } else {
                HStack {
                    Stat(title: "Moyenne", value: nights.mean?.hoursText ?? "–")
                    Stat(title: "Écart de coucher", value: days.compactMap(\.bedtimeMinutes).standardDeviation.map { "± \($0.french()) min" } ?? "–")
                }
                Chart {
                    ForEach(days) { day in
                        ForEach(parts(day), id: \.0) { stage, hours in
                            BarMark(x: .value("Jour", day.day, unit: .day), y: .value("Heures", hours), width: 14).foregroundStyle(stage.color)
                        }
                    }
                    RuleMark(y: .value("Objectif", model.settings.sleepGoalHours)).foregroundStyle(.white.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisValueLabel(format: .dateTime.day(), centered: true) } }
                .frame(height: 170)
                .accessibilityLabel("Durée de sommeil des 14 dernières nuits")
            }
        }
    }

    /// Sans phases mesurées, la nuit entière s'affiche d'une seule couleur.
    private func parts(_ day: DayMetrics) -> [(SleepStage, Double)] {
        guard let total = day.sleepHours else { return [] }
        guard let deep = day.deepHours, let rem = day.remHours else { return [(.core, total)] }
        return [(.deep, deep), (.core, max(0, total - deep - rem)), (.rem, rem)]
    }

    private func clock(_ minutes: Double?) -> String {
        guard let minutes else { return "–" }
        let value = (Int(minutes.rounded()) + 1440) % 1440
        return "\(value / 60) h \(String(format: "%02d", value % 60))"
    }
}
