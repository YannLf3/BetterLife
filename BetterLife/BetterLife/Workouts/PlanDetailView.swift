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

struct ProgramView: View {
    @Environment(AppModel.self) private var model
    @State private var start = ReturnProgram.suggestedStart()

    var body: some View {
        @Bindable var model = model
        let begun = model.settings.programStart
        let current = begun.flatMap { ReturnProgram.week(on: .now, start: $0) }
        ThemedList(glow: Theme.load) {
            Section {
                if let begun {
                    LabeledContent("Début", value: begun.formatted(.dateTime.day().month(.wide).year().locale(.french)))
                    Button("Arrêter le programme", role: .destructive) { model.settings.programStart = nil }
                } else {
                    DatePicker("Semaine de début", selection: $start, in: Calendar.betterLife.startOfWeek(for: .now)..., displayedComponents: .date)
                    Button("Démarrer le programme") { model.settings.programStart = Calendar.betterLife.startOfWeek(for: start) }.fontWeight(.semibold)
                }
                TrainingDaysPicker(days: $model.settings.trainingDays)
            } footer: {
                Text("Le programme commence un lundi et place les séances sur tes jours de sport. Choisis au moins trois jours. Ce sont des conseils de bien-être : en cas de douleur ou de problème de santé, demande l'avis d'un médecin.")
            }
            ForEach(ReturnProgram.weeks) { week in
                Section {
                    Text(week.focus).foregroundStyle(.secondary)
                    ForEach(Array(week.sessions.enumerated()), id: \.offset) { _, session in
                        LabeledContent(DefaultPlans.all.first { $0.id == session.planID }?.name ?? "", value: "\(session.rounds) tour\(session.rounds > 1 ? "s" : "")")
                    }
                } header: {
                    HStack {
                        Text("Semaine \(week.number) : \(week.title)")
                        if week.number == current?.number { Spacer(); Text("En cours").foregroundStyle(Theme.load) }
                    }
                }
            }
        }
        .navigationTitle("Programme de reprise")
        .navigationBarTitleDisplayMode(.inline)
    }
}
