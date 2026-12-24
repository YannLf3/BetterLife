import BetterLifeKit
import SwiftUI

struct ProgramView: View {
    @Environment(AppModel.self) private var model
    @State private var start = TrainingProgram.suggestedStart()
    @State private var chosen: TrainingGoal?
    @State private var confirmStop = false

    var body: some View {
        @Bindable var model = model
        let run = model.settings.currentProgram
        let isDone = run.map { Calendar.betterLife.daysBetween($0.start, .now) >= 7 * TrainingProgram.weeks($0.goal).count } ?? false
        let goal = run.flatMap { isDone ? nil : $0.goal } ?? chosen ?? suggested(after: run?.goal ?? model.settings.pastPrograms.last?.goal)
        ThemedList(glow: Theme.load) {
            if let run, isDone { ReviewSections(run: run) }
            Section {
                if let run, !isDone {
                    LabeledContent("Objectif", value: run.goal.title)
                    LabeledContent("Début", value: run.start.formatted(.dateTime.day().month(.wide).year().locale(.french)))
                    Button("Arrêter le programme", role: .destructive) { confirmStop = true }
                        .confirmationDialog("Arrêter le programme ?", isPresented: $confirmStop, titleVisibility: .visible) {
                            Button("Arrêter", role: .destructive) { model.stopProgram() }
                        }
                } else {
                    ForEach(TrainingGoal.allCases) { item in
                        Button { chosen = item } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.title).font(.system(.headline, design: .rounded))
                                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: item == goal ? "checkmark.circle.fill" : "circle").foregroundStyle(item == goal ? Theme.load : .secondary)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(item == goal ? .isSelected : [])
                    }
                    DatePicker("Semaine de début", selection: $start, in: Calendar.betterLife.startOfWeek(for: .now)..., displayedComponents: .date)
                    Button("Démarrer le programme") { model.startProgram(goal, on: start) }.fontWeight(.semibold)
                }
                TrainingDaysPicker(days: $model.settings.trainingDays)
            } header: {
                Text(isDone ? "La suite" : "Programme de 8 semaines")
            } footer: {
                Text("Le programme commence un lundi et place les séances sur tes jours de sport. Choisis au moins trois jours. Ses séances s'ajoutent à « Mes séances ». Ce sont des conseils de bien-être : en cas de douleur ou de problème de santé, demande l'avis d'un médecin.")
            }
            if !model.settings.pastPrograms.isEmpty {
                Section("Cycles précédents") {
                    ForEach(model.settings.pastPrograms.reversed()) { past in
                        NavigationLink { ThemedList(glow: Theme.load) { ReviewSections(run: past) }.navigationTitle(past.goal.title).navigationBarTitleDisplayMode(.inline) } label: {
                            LabeledContent(past.goal.title, value: past.start.formatted(.dateTime.day().month().year().locale(.french)))
                        }
                    }
                }
            }
            let current = run.flatMap { TrainingProgram.week(on: .now, start: $0.start, goal: $0.goal) }
            ForEach(TrainingProgram.weeks(goal)) { week in
                Section {
                    Text(week.focus).foregroundStyle(.secondary)
                    ForEach(Array(week.sessions.enumerated()), id: \.offset) { _, session in
                        LabeledContent(session.plan?.name ?? "", value: "\(session.rounds) tour\(session.rounds > 1 ? "s" : "")")
                    }
                } header: {
                    HStack {
                        Text("Semaine \(week.number) : \(week.title)")
                        if week.number == current?.number { Spacer(); Text("En cours").foregroundStyle(Theme.load) }
                    }
                }
            }
        }
        .navigationTitle("Mon programme")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Après la reprise, la force. Sinon, on change d'objectif à chaque cycle.
    private func suggested(after last: TrainingGoal?) -> TrainingGoal {
        switch last {
        case nil: .restart
        case .restart, .mobility: .strength
        case .strength: .cardio
        case .cardio: .mobility
        }
    }
}

/// Avant / après d'un cycle.
private struct ReviewSections: View {
    let run: ProgramRun
    @Environment(AppModel.self) private var model

    var body: some View {
        if let review = model.review(run) {
            Section {
                LabeledContent("Séances faites", value: "\(review.sessionsDone) pour \(review.sessionsPlanned) prévues")
                ForEach(review.rows) { row in
                    change(row.metric.title, row.metric.format(row.before), row.metric.format(row.after), percent: row.before == 0 ? nil : (row.after / row.before - 1) * 100, metric: row.metric)
                }
            } header: {
                HStack { Text("Avant / après : \(run.goal.title)"); Spacer(); DemoBadge(isShort: true) }
            } footer: {
                Text("Moyenne autour du début du cycle, comparée aux deux dernières semaines (trois pour la VO2 max).")
            }
            if !review.exercises.isEmpty {
                Section("Meilleure série") {
                    ForEach(review.exercises) { row in
                        let exercise = ExerciseLibrary.exercise(row.exerciseID)
                        change(exercise?.name ?? row.exerciseID, "\(row.before)", "\(row.after) \(exercise?.unit ?? "")",
                               percent: (Double(row.after) / Double(row.before) - 1) * 100, metric: nil)
                    }
                }
            }
        } else {
            Section { Text("Pas assez de recul pour comparer ce cycle.").foregroundStyle(.secondary) }
        }
    }

    private func change(_ title: String, _ before: String, _ after: String, percent: Double?, metric: Metric?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                if let percent { ChangeLabel(change: percent, isGood: metric.map { $0.isGood(percent) } ?? (percent > 0)) }
            }
            Text("\(before) → \(after)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit().accessibilityLabel("de \(before) à \(after)")
        }
        .accessibilityElement(children: .combine)
    }
}
