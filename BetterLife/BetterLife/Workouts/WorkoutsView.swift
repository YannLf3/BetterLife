import BetterLifeKit
import SwiftData
import SwiftUI

struct WorkoutsView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WorkoutTemplate.order) private var templates: [WorkoutTemplate]
    @Query(sort: \WorkoutLog.date, order: .reverse) private var logs: [WorkoutLog]
    @Query(sort: \ProgressionEntry.date, order: .reverse) private var adjustments: [ProgressionEntry]
    @State private var edited: WorkoutPlan?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(templates) { template in
                        Button { edited = template.plan } label: { PlanRow(plan: template.plan) }.buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        offsets.map { templates[$0] }.forEach(model.context.delete)
                        model.saveChanges()
                    }
                    .onMove { source, destination in
                        var list = templates
                        list.move(fromOffsets: source, toOffset: destination)
                        for (index, template) in list.enumerated() { template.order = index }
                        model.saveChanges()
                    }
                } header: {
                    Text("Mes séances")
                } footer: {
                    Text("Lance une séance depuis ta montre. La difficulté s'ajuste ensuite toute seule.")
                }

                Section("Historique") {
                    if logs.isEmpty { Text("Aucune séance faite pour l'instant.").foregroundStyle(.secondary) }
                    ForEach(logs.prefix(30)) { log in
                        if let result = log.result {
                            NavigationLink { WorkoutLogView(result: result) } label: {
                                VStack(alignment: .leading) {
                                    Text(result.planName)
                                    Text("\(result.date.formatted(.dateTime.weekday().day().month().locale(.french))) · \(max(1, Int(result.durationSeconds / 60))) min · ressenti \(result.feeling)/5")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if !adjustments.isEmpty {
                    Section("Progression") {
                        ForEach(adjustments.prefix(30)) { entry in
                            let exercise = ExerciseLibrary.exercise(entry.exerciseID)
                            HStack {
                                Image(systemName: entry.to > entry.from ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                                    .foregroundStyle(entry.to > entry.from ? .green : .orange)
                                VStack(alignment: .leading) {
                                    Text("\(exercise?.name ?? entry.exerciseID) : \(entry.from) puis \(entry.to) \(exercise?.unit ?? "")")
                                    Text("\(entry.planName) · \(entry.date.formatted(.dateTime.day().month().locale(.french)))")
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .navigationTitle("Séances")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Nouvelle séance", systemImage: "plus") { edited = WorkoutPlan(name: "", rounds: 3, steps: []) }
                }
            }
            .sheet(item: $edited) { plan in
                PlanEditor(plan: plan) { save($0) }
            }
        }
    }

    private func save(_ plan: WorkoutPlan) {
        if let template = templates.first(where: { $0.id == plan.id }) {
            template.plan = plan
        } else {
            model.context.insert(WorkoutTemplate(plan, order: (templates.last?.order ?? -1) + 1))
        }
        model.saveChanges()
    }
}

private struct PlanRow: View {
    let plan: WorkoutPlan
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.name).font(.headline)
                Text("\(plan.rounds) tour\(plan.rounds > 1 ? "s" : "") · \(plan.steps.count) exercice\(plan.steps.count > 1 ? "s" : "") · env. \(plan.estimatedMinutes) min")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .contentShape(.rect)
    }
}

private struct WorkoutLogView: View {
    let result: WorkoutResult
    var body: some View {
        List(result.steps) { step in
            let exercise = ExerciseLibrary.exercise(step.exerciseID)
            LabeledContent {
                Text("\(step.done)/\(step.target)").monospacedDigit().foregroundStyle(step.done >= step.target ? .green : .orange)
            } label: {
                Label(exercise?.name ?? step.exerciseID, systemImage: exercise?.symbol ?? "figure.run")
                Text("Tour \(step.round)")
            }
        }
        .navigationTitle(result.planName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
