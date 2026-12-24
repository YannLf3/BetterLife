import BetterLifeKit
import SwiftUI

struct MindPage: View {
    @Environment(WatchModel.self) private var model
    @State private var isBreathing = false
    @State private var isLogging = false
    @State private var isCheckingIn = false

    var body: some View {
        NavigationStack {
            ScrollView { VStack(spacing: 10) {
                Button { isBreathing = true } label: { Label("Respirer 2 min", systemImage: "wind") }.tint(Theme.sleep)
                Button { isLogging = true } label: { Label("Mon humeur", systemImage: "face.smiling") }.tint(Theme.mind)
                Button { isCheckingIn = true } label: {
                    Label(model.payload.checkIn.map { "Ma forme : \($0)/5" } ?? "Ma forme réelle", systemImage: "hand.raised.fingers.spread.fill")
                }
                .tint(Theme.habits)
            } }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(.black)
            .navigationTitle("Mental")
        }
        .fullScreenCover(isPresented: $isBreathing) { WatchBreathing() }
        .sheet(isPresented: $isLogging) { WatchMood() }
        .sheet(isPresented: $isCheckingIn) { WatchCheckIn() }
    }
}

private struct WatchBreathing: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date.now

    var body: some View {
        BreathingFlower(start: start)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                let end = start.addingTimeInterval(120)
                // Vibration à chaque changement de souffle : on peut fermer les yeux.
                while !Task.isCancelled, Date.now < end {
                    let elapsed = Date.now.timeIntervalSince(start).truncatingRemainder(dividingBy: BreathingRhythm.cycle)
                    let next = elapsed < BreathingRhythm.inhale ? BreathingRhythm.inhale : BreathingRhythm.cycle
                    try? await Task.sleep(for: .seconds(next - elapsed + 0.02))
                    if !Task.isCancelled { Haptics.play(BreathingRhythm.isInhaling(Date.now.timeIntervalSince(start)) ? .start : .stop) }
                }
                if !Task.isCancelled { dismiss() }
            }
            .onDisappear {
                let start = start, end = min(Date.now, start.addingTimeInterval(120))
                Task { await model.saveBreathing(start: start, end: end) }
            }
    }
}

private struct WatchMood: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    private static let choices: [(String, Double, String)] = [
        ("Très agréable", 0.9, "sun.max.fill"), ("Agréable", 0.45, "cloud.sun.fill"), ("Neutre", 0, "cloud.fill"),
        ("Désagréable", -0.45, "cloud.rain.fill"), ("Très désagréable", -0.9, "cloud.bolt.rain.fill")
    ]

    var body: some View {
        List(Self.choices, id: \.0) { title, valence, symbol in
            Button {
                Task { await model.saveMood(valence) }
                dismiss()
            } label: { Label(title, systemImage: symbol) }
        }
    }
}

private struct WatchCheckIn: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List((1...5).reversed(), id: \.self) { value in
            Button {
                model.saveCheckIn(value)
                dismiss()
            } label: {
                HStack {
                    Text("\(value)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(Theme.habits).frame(width: 28)
                    Text(CheckInText.labels[value - 1])
                }
            }
        }
    }
}
