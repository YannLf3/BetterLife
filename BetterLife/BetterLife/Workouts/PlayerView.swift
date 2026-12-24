import BetterLifeKit
import SwiftData
import SwiftUI

/// Séance guidée sur l'iPhone. L'écran reste allumé.
struct PlayerView: View {
    @Environment(AppModel.self) private var model
    private var workout: WorkoutManager { model.workout }
    @State private var confirmEnd = false

    var body: some View {
        Group {
            switch workout.stage {
            case .running: running
            case .summary: WorkoutSummary()
            case .saving, .idle: ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ScreenGlow(color: workout.phase?.isRest == true ? Theme.water : Theme.load) }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder private var running: some View {
        if let phase = workout.phase {
            let color = phase.isRest ? Theme.water : phase.section == .main ? Theme.load : Theme.mind
            VStack(spacing: 18) {
                HStack {
                    Button("Terminer", systemImage: "xmark") { confirmEnd = true }.labelStyle(.iconOnly)
                    Spacer()
                    Text(title(phase)).font(.system(.headline, design: .rounded))
                    Spacer()
                    Button("Voix", systemImage: workout.isVoiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill") { workout.isVoiceEnabled.toggle() }.labelStyle(.iconOnly)
                }
                .font(.title3)
                ProgressView(value: Double(workout.index), total: Double(max(1, workout.phases.count))).tint(color)
                Spacer(minLength: 0)
                switch phase.kind {
                case .exercise(let step):
                    ExerciseFigure(exerciseID: step.exerciseID, color: color).frame(maxWidth: 300)
                    Text(step.exercise?.name ?? "").font(.system(.title, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
                    counter(workout.remaining.map(clock) ?? "× \(step.target)", color)
                    Text(step.exercise?.instructions ?? "").foregroundStyle(.secondary).multilineTextAlignment(.center)
                case .rest:
                    if let next = workout.nextExercise { ExerciseFigure(exerciseID: next.exerciseID, color: color).frame(maxWidth: 220).opacity(0.6) }
                    Text("Repos").font(.system(.title, design: .rounded, weight: .bold))
                    counter(clock(workout.remaining ?? 0), color)
                }
                if let next = workout.nextExercise {
                    Text("Ensuite : \(next.exercise?.name ?? ""), \(next.targetText)").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if phase.section != .main {
                    Button(phase.section == .warmup ? "Passer l'échauffement" : "Passer le retour au calme") { workout.skipSection() }.font(.subheadline.weight(.semibold))
                }
                HStack(spacing: 12) {
                    Button { workout.togglePause() } label: { Label(workout.isPaused ? "Reprendre" : "Pause", systemImage: workout.isPaused ? "play.fill" : "pause.fill") }
                        .buttonStyle(BigButtonStyle(color: workout.isPaused ? color : Color(white: 0.75)))
                    if phase.duration == nil {
                        Button { workout.advance(completed: true) } label: { Label("Fait", systemImage: "checkmark") }.buttonStyle(BigButtonStyle(color: color))
                    } else {
                        Button { workout.advance(completed: false) } label: { Label("Passer", systemImage: "forward.fill") }.buttonStyle(BigButtonStyle(color: color))
                    }
                }
            }
            .padding(20)
            .confirmationDialog("Terminer la séance maintenant ?", isPresented: $confirmEnd, titleVisibility: .visible) {
                Button("Terminer", role: .destructive) { Task { await workout.finish() } }
            }
        }
    }

    private func title(_ phase: WorkoutPlan.Phase) -> String {
        switch phase.section {
        case .warmup: "Échauffement"
        case .main: "Tour \(phase.round) sur \(workout.plan?.rounds ?? 1)"
        case .cooldown: "Retour au calme"
        }
    }

    private func counter(_ text: String, _ color: Color) -> some View {
        Text(text).font(.system(size: 68, weight: .bold, design: .rounded)).foregroundStyle(color).monospacedDigit().contentTransition(.numericText())
    }

    private func clock(_ seconds: Int) -> String { String(format: "%d:%02d", seconds / 60, seconds % 60) }
}

private struct WorkoutSummary: View {
    @Environment(AppModel.self) private var model
    @Query private var logs: [WorkoutLog]
    @State private var feeling = 3
    private static let labels = ["Très facile", "Facile", "Correct", "Dur", "Épuisant"]

    var body: some View {
        @Bindable var workout = model.workout
        let previous = logs.compactMap(\.result)
        let best = Dictionary(PersonalRecords.all(previous).map { ($0.exerciseID, $0.value) }, uniquingKeysWith: max)
        let done = Dictionary(grouping: workout.results, by: \.exerciseID).compactMapValues { $0.map(\.done).max() }
        let beaten = done.filter { id, value in best[id].map { value > $0 } ?? false }.sorted { $0.key < $1.key }
        NavigationStack {
            ThemedList(glow: Theme.load) {
                Section("Ressenti") {
                    HStack {
                        ForEach(1...5, id: \.self) { value in
                            Button { feeling = value } label: {
                                Text("\(value)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(feeling == value ? .black : .primary)
                                    .frame(maxWidth: .infinity, minHeight: 46)
                                    .background(feeling == value ? AnyShapeStyle(Theme.load.gradient) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Self.labels[value - 1])
                            .accessibilityAddTraits(feeling == value ? .isSelected : [])
                        }
                    }
                    Text(Self.labels[feeling - 1]).foregroundStyle(.secondary)
                }
                if !beaten.isEmpty {
                    Section("Records battus") { ForEach(beaten, id: \.key) { RecordLabel(record: PersonalRecord(exerciseID: $0.key, value: $0.value, date: .now)) } }
                }
                Section {
                    ForEach($workout.results) { $step in
                        let exercise = ExerciseLibrary.exercise(step.exerciseID)
                        Stepper(value: $step.done, in: 0...600, step: exercise?.kind == .duration ? 5 : 1) {
                            Text(exercise?.name ?? "")
                            Text("Tour \(step.round) : \(step.done)/\(step.target)").font(.subheadline).foregroundStyle(step.done >= step.target ? Theme.load : Theme.mind)
                        }
                    }
                } header: { Text("Fait réellement") } footer: { if !workout.savedInHealth { Text("Séance non enregistrée dans Santé.") } }
            }
            .navigationTitle("Bravo !")
            .safeAreaInset(edge: .bottom) {
                Button("Enregistrer") { workout.saveSummary(feeling: feeling) }.buttonStyle(BigButtonStyle()).padding()
            }
        }
    }
}
