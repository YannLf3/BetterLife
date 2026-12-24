import BetterLifeKit
import SwiftUI

/// Modifie une copie de la séance : « Annuler » ne laisse aucune trace.
struct PlanEditor: View {
    @State var plan: WorkoutPlan
    let onSave: (WorkoutPlan) -> Void
    @State private var isAdding = false
    @Environment(\.dismiss) private var dismiss

    private var isValid: Bool { !plan.steps.isEmpty && !plan.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            ThemedList(glow: Theme.load) {
                Section {
                    TextField("Nom de la séance", text: $plan.name)
                    Stepper("\(plan.rounds) tour\(plan.rounds > 1 ? "s" : "")", value: $plan.rounds, in: 1...10)
                    Toggle("Échauffement et retour au calme", isOn: Binding(get: { plan.hasWarmup ?? true }, set: { plan.hasWarmup = $0 }))
                } footer: {
                    if !plan.steps.isEmpty { Text("Durée estimée : \(plan.estimatedMinutes) min") }
                }
                Section {
                    ForEach($plan.steps) { $step in StepEditor(step: $step) }
                        .onDelete { plan.steps.remove(atOffsets: $0) }
                        .onMove { plan.steps.move(fromOffsets: $0, toOffset: $1) }
                    Button("Ajouter un exercice", systemImage: "plus") { isAdding = true }
                } header: {
                    HStack {
                        Text("Exercices")
                        Spacer()
                        if plan.steps.count > 1 { EditButton().font(.subheadline) }
                    }
                }
            }
            .navigationTitle("Séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        onSave(plan)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
            .sheet(isPresented: $isAdding) {
                ExercisePicker { exercise in
                    plan.steps.append(WorkoutStep(exerciseID: exercise.id, target: exercise.defaultTarget))
                }
            }
        }
        .interactiveDismissDisabled()
    }
}

private struct StepEditor: View {
    @Binding var step: WorkoutStep

    var body: some View {
        if let exercise = step.exercise {
            let isDuration = exercise.kind == .duration
            VStack(alignment: .leading, spacing: 8) {
                HStack { ExerciseFigure(exerciseID: exercise.id, isAnimated: false).frame(width: 44); Text(exercise.name).font(.system(.headline, design: .rounded)) }
                Stepper("\(step.target) \(exercise.unit)", value: $step.target, in: isDuration ? 5...600 : 1...100, step: isDuration ? 5 : 1)
                Stepper("Repos \(step.restSeconds) s", value: $step.restSeconds, in: 0...300, step: 5)
            }
            .padding(.vertical, 4)
        }
    }
}

private struct ExercisePicker: View {
    let onPick: (Exercise) -> Void
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ThemedList(glow: Theme.load) {
                ForEach(Exercise.Category.allCases) { category in
                    let exercises = ExerciseLibrary.all.filter { $0.category == category && (search.isEmpty || $0.name.localizedStandardContains(search)) }
                    if !exercises.isEmpty { Section(category.rawValue) { ForEach(exercises) { row($0) } } }
                }
            }
            .searchable(text: $search, prompt: "Chercher un exercice")
            .navigationTitle("Exercices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }
    }

    private func row(_ exercise: Exercise) -> some View {
        Button {
            onPick(exercise)
            dismiss()
        } label: {
            HStack(spacing: 14) {
                ExerciseFigure(exerciseID: exercise.id).frame(width: 72)
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name).font(.system(.headline, design: .rounded))
                    Text(exercise.instructions).font(.subheadline).foregroundStyle(.secondary)
                    Text(["Facile", "Moyen", "Difficile"][exercise.difficulty - 1]).font(.caption.weight(.semibold))
                        .foregroundStyle([Theme.load, Theme.mind, Theme.recovery][exercise.difficulty - 1])
                }
            }
        }
        .buttonStyle(.plain)
    }
}
