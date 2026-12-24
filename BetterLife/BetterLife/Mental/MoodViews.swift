import BetterLifeKit
import Charts
import SwiftUI

extension Color {
    /// Du violet (désagréable) au vert (agréable), en passant par l'ambre.
    static func mood(_ valence: Double) -> Color {
        valence < 0 ? Theme.mind.mix(with: Theme.sleep, by: min(1, -valence * 1.6)) : Theme.mind.mix(with: Theme.load, by: min(1, valence * 1.6))
    }
}

/// Raccourci sur l'écran Aujourd'hui.
struct MoodCard: View {
    @Environment(AppModel.self) private var model
    @State private var isLogging = false
    @State private var isBreathing = false

    var body: some View {
        let mood = model.todayMetrics?.mood
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    TileTitle("Dans ta tête", symbol: "brain.head.profile", color: Theme.mind)
                    Text(MoodText.label(mood) ?? "Comment tu te sens ?").font(.system(.headline, design: .rounded))
                }
                Spacer()
                circleButton("Respirer", "wind", Theme.sleep) { isBreathing = true }
                circleButton("Noter mon humeur", "plus", Theme.mind) { isLogging = true }
            }
        }
        .sheet(isPresented: $isLogging) { MoodLogger() }
        .fullScreenCover(isPresented: $isBreathing) { BreathingScreen() }
    }

    private func circleButton(_ label: String, _ symbol: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.weight(.bold)).foregroundStyle(.black).frame(width: 46, height: 46).background(color.gradient, in: .circle)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

struct MoodLogger: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var valence = 0.0
    @State private var labels: Set<String> = []
    @State private var causes: Set<String> = []
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            TilePage(glow: .mood(valence)) {
                VStack(spacing: 16) {
                    flower.frame(width: 170, height: 170)
                    Text(MoodText.label(valence) ?? "").font(.system(.title2, design: .rounded, weight: .bold)).contentTransition(.opacity)
                    Slider(value: $valence, in: -1...1) { Text("Humeur") } minimumValueLabel: { Image(systemName: "cloud.rain.fill") } maximumValueLabel: { Image(systemName: "sun.max.fill") }
                        .tint(.mood(valence))
                        .accessibilityValue(MoodText.label(valence) ?? "")
                }
                .padding(.vertical)
                Card {
                    Text("Ce que tu ressens").font(.system(.headline, design: .rounded))
                    chips(MoodEntry.suggestedLabels(for: valence), selection: $labels)
                }
                Card {
                    Text("Ce qui joue le plus").font(.system(.headline, design: .rounded))
                    chips(MoodEntry.suggestedCauses, selection: $causes)
                }
            }
            .navigationTitle("Mon humeur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save).disabled(isSaving) }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var flower: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                GeometryReader { Petal(index: index, gap: $0.size.width * 0.03).fill(Color.mood(valence).gradient) }
            }
        }
        .scaleEffect(0.6 + 0.4 * (valence + 1) / 2)
        .rotationEffect(.degrees(valence * 45))
        .animation(.smooth, value: valence)
        .accessibilityHidden(true)
    }

    private func chips(_ names: [String], selection: Binding<Set<String>>) -> some View {
        FlowLayout {
            ForEach(names, id: \.self) { name in
                let isOn = selection.wrappedValue.contains(name)
                Button { if isOn { selection.wrappedValue.remove(name) } else { selection.wrappedValue.insert(name) } } label: {
                    Text(name).font(.subheadline.weight(.medium))
                        .foregroundStyle(isOn ? .black : .primary)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(isOn ? AnyShapeStyle(Color.mood(valence).gradient) : AnyShapeStyle(.white.opacity(0.09)), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func save() {
        isSaving = true
        // Une émotion cochée puis masquée par le curseur ne doit pas être enregistrée.
        let visible = labels.intersection(MoodEntry.suggestedLabels(for: valence))
        Task {
            if await model.saveMood(MoodEntry(valence: valence, labels: visible.sorted(), causes: causes.sorted())) {
                Haptics.play(.success)
                dismiss()
            }
            isSaving = false
        }
    }
}

struct MoodView: View {
    @Environment(AppModel.self) private var model
    @State private var isLogging = false

    var body: some View {
        let days = Array(model.metrics.suffix(30))
        let noted = days.filter { $0.mood != nil }
        TilePage(glow: Theme.mind) {
            DemoBadge()
            Card {
                TileTitle("30 derniers jours", symbol: "brain.head.profile", color: Theme.mind)
                if noted.isEmpty {
                    Text("Rien de noté pour l'instant.").foregroundStyle(.secondary)
                } else {
                    HStack {
                        Stat(title: "Humeur moyenne", value: MoodText.label(noted.compactMap(\.mood).mean) ?? "–")
                        Stat(title: "Jours notés", value: "\(noted.count) / 30")
                    }
                    Chart(noted) { day in
                        BarMark(x: .value("Jour", day.day, unit: .day), yStart: .value("Neutre", 0), yEnd: .value("Humeur", day.mood ?? 0), width: 6)
                            .foregroundStyle(Color.mood(day.mood ?? 0)).cornerRadius(3)
                    }
                    .chartYScale(domain: -1...1)
                    .chartYAxis { AxisMarks(values: [-1, 0, 1]) { value in
                        AxisGridLine()
                        AxisValueLabel { Text(["−", "0", "+"][(value.as(Int.self) ?? 0) + 1]) }
                    } }
                    .frame(height: 160)
                    .accessibilityLabel("Humeur des 30 derniers jours")
                }
            }
            Button { isLogging = true } label: { Label("Noter mon humeur", systemImage: "plus") }.buttonStyle(BigButtonStyle(color: Theme.mind))
            ranking("Ce que tu ressens le plus", MoodAnalyzer.ranking(days, \.moodLabels))
            ranking("Ce qui joue sur ton humeur", MoodAnalyzer.ranking(days, \.moodCauses))
            if !noted.isEmpty {
                Text("La couleur montre l'humeur moyenne des jours concernés. Ce n'est pas forcément la cause.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("État d'esprit")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isLogging) { MoodLogger() }
    }

    @ViewBuilder private func ranking(_ title: String, _ items: [MoodAnalyzer.Item]) -> some View {
        if let top = items.first?.count {
            Card {
                Text(title).font(.system(.headline, design: .rounded))
                ForEach(items.prefix(6)) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(item.name)
                            Spacer()
                            Text("\(item.count) j").foregroundStyle(.secondary).monospacedDigit()
                        }
                        .font(.subheadline)
                        GeometryReader { Capsule().fill(Color.mood(item.averageMood).gradient).frame(width: $0.size.width * Double(item.count) / Double(top)) }.frame(height: 8)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.name)
                    .accessibilityValue("\(item.count) jours, humeur moyenne : \(MoodText.label(item.averageMood) ?? "")")
                }
            }
        }
    }
}
