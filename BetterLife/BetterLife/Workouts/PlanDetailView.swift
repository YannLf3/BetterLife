import BetterLifeKit
import SwiftUI

struct PlanDetailView: View {
    let template: WorkoutTemplate
    let onEdit: (WorkoutPlan) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let plan = template.plan
        TilePage(glow: Theme.load) {
            HStack {
                Stat(title: "Durée", value: "\(plan.estimatedMinutes) min")
                Stat(title: "Tours", value: "\(plan.rounds)")
                Stat(title: "Échauffement", value: plan.hasWarmup ?? true ? "Oui" : "Non")
            }
            .padding(.vertical, 8)
            Button { model.startWorkout(plan) } label: { Label("Commencer", systemImage: "play.fill") }
                .buttonStyle(BigButtonStyle()).disabled(plan.phases.isEmpty)
            Text("Tu peux aussi la lancer depuis ta montre, avec ta fréquence cardiaque en direct.").font(.footnote).foregroundStyle(.secondary)
            ForEach(plan.steps) { step in
                if let exercise = step.exercise {
                    Card {
                        HStack(spacing: 14) {
                            ExerciseFigure(exerciseID: exercise.id).frame(width: 104)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.name).font(.system(.headline, design: .rounded))
                                Text(step.targetText).font(.system(.subheadline, design: .rounded, weight: .bold)).foregroundStyle(Theme.load)
                                Text(exercise.instructions).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Modifier") { onEdit(plan) } }
    }
}
