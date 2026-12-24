import BetterLifeKit
import SwiftUI

struct WorkoutPlayerView: View {
    @Environment(WorkoutManager.self) private var workout
    @State private var page = 1

    var body: some View {
        TabView(selection: $page) {
            controls.tag(0)
            current.tag(1)
        }
        .tabViewStyle(.page)
        .onChange(of: workout.index) { page = 1 }
    }

    @ViewBuilder private var current: some View {
        if let phase = workout.phase {
            VStack(spacing: 4) {
                HStack {
                    Text(phase.section == .warmup ? "Échauffement" : phase.section == .cooldown ? "Retour au calme" : "Tour \(phase.round)/\(workout.plan?.rounds ?? 1)")
                    if let heartRate = workout.heartRate {
                        Label("\(Int(heartRate))", systemImage: "heart.fill").foregroundStyle(.red)
                            .accessibilityLabel("\(Int(heartRate)) battements par minute")
                    }
                }
                .font(.caption2)
                .frame(maxWidth: .infinity, alignment: .leading) // l'heure occupe le coin droit

                switch phase.kind {
                case .exercise(let step):
                    HStack(spacing: 6) {
                        // Taille fixe : sinon le texte et les boutons prennent toute la place.
                        ExerciseFigure(exerciseID: step.exerciseID, color: phase.section == .main ? Theme.load : Theme.mind).frame(width: 78, height: 78)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(step.exercise?.name ?? "").font(.system(.headline, design: .rounded)).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                            Text(workout.remaining.map(clock) ?? "× \(step.target)")
                                .font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                case .rest:
                    Text("Repos").font(.headline).foregroundStyle(Theme.water)
                    Text(clock(workout.remaining ?? 0)).font(.system(size: 50, weight: .bold, design: .rounded)).monospacedDigit()
                }
                if let next = workout.nextExercise {
                    Text("Ensuite : \(next.exercise?.name ?? ""), \(next.targetText)").font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                if workout.isPaused {
                    Button("Reprendre", systemImage: "play.fill") { workout.togglePause() }.tint(Theme.load)
                } else if phase.duration == nil {
                    Button("Fait", systemImage: "checkmark") { workout.advance(completed: true) }.tint(Theme.load)
                } else {
                    Button("Passer", systemImage: "forward.fill") { workout.advance(completed: false) }
                }
            }
            .padding(.horizontal)
        }
    }

    private var controls: some View {
        @Bindable var workout = workout
        return ScrollView {
            VStack(spacing: 8) {
                Button(workout.isPaused ? "Reprendre" : "Pause", systemImage: workout.isPaused ? "play.fill" : "pause.fill") {
                    workout.togglePause()
                    if !workout.isPaused { page = 1 }
                }
                .tint(.yellow)
                if let section = workout.phase?.section, section != .main {
                    Button(section == .warmup ? "Passer l'échauffement" : "Passer le retour au calme", systemImage: "forward.end.fill") { workout.skipSection() }
                }
                Button("Passer l'étape", systemImage: "forward.fill") { workout.advance(completed: false) }
                Toggle("Voix", isOn: $workout.isVoiceEnabled)
                Button("Terminer", systemImage: "xmark") { Task { await workout.finish() } }.tint(.red)
                Text("\(Int(workout.calories)) kcal").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
        }
    }

    private func clock(_ seconds: Int) -> String { String(format: "%d:%02d", seconds / 60, seconds % 60) }
}

struct WorkoutSummaryView: View {
    @Environment(WorkoutManager.self) private var workout
    @State private var feeling = 3

    private static let labels = ["Très facile", "Facile", "Correct", "Dur", "Épuisant"]

    var body: some View {
        @Bindable var workout = workout
        NavigationStack {
            List {
                Section("Ressenti") {
                    Stepper(value: $feeling, in: 1...5) { Text("\(feeling)/5 \(Self.labels[feeling - 1])").font(.footnote) }
                }
                Section("Fait réellement") {
                    ForEach($workout.results) { $step in
                        let exercise = ExerciseLibrary.exercise(step.exerciseID)
                        Stepper(value: $step.done, in: 0...600, step: exercise?.kind == .duration ? 5 : 1) {
                            VStack {
                                Text(exercise?.name ?? "").font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                                Text("\(step.done)/\(step.target)").foregroundStyle(step.done >= step.target ? Theme.load : Theme.mind)
                                Text("tour \(step.round)").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section {
                    Button("Enregistrer") { workout.saveSummary(feeling: feeling) }.tint(Theme.load)
                } footer: {
                    if !workout.savedInHealth { Text("Séance non enregistrée dans Santé.") }
                }
            }
            .navigationTitle("Bravo !")
        }
    }
}
