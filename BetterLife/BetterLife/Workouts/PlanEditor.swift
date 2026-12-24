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
            List {
                Section {
                    TextField("Nom de la séance", text: $plan.name)
                    Stepper("\(plan.rounds) tour\(plan.rounds > 1 ? "s" : "")", value: $plan.rounds, in: 1...10)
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
                Label(exercise.name, systemImage: exercise.symbol).font(.headline)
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
            List(ExerciseLibrary.all.filter { search.isEmpty || $0.name.localizedStandardContains(search) }) { exercise in
                Button {
                    onPick(exercise)
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: exercise.symbol).font(.title2).frame(width: 36).foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name).font(.headline)
                            Text(exercise.instructions).font(.subheadline).foregroundStyle(.secondary)
                            Text(["Facile", "Moyen", "Difficile"][exercise.difficulty - 1]).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .searchable(text: $search, prompt: "Chercher un exercice")
            .navigationTitle("Exercices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}
