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
        let results = logs.compactMap(\.result)
        NavigationStack {
            ThemedList(glow: Theme.load) {
                Section {
                    WeekPlanRow(week: model.week)
                    NavigationLink { ProgramView() } label: { programLabel }
                } header: { HStack { Text("Ma semaine"); Spacer(); DemoBadge(isShort: true) } }

                Section {
                    ForEach(templates) { template in
                        NavigationLink { PlanDetailView(template: template) { edited = $0 } } label: { PlanRow(plan: template.plan) }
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
                    Text("À faire sur l'iPhone ou sur la montre. La difficulté s'ajuste ensuite toute seule.")
                }

                Section("Historique") {
                    let items = HistoryItem.merge(sessions: model.sessions, results: results)
                    if items.isEmpty { Text("Aucune séance faite pour l'instant.").foregroundStyle(.secondary) }
                    ForEach(items.prefix(4)) { HistoryRow(item: $0) }
                    if items.count > 4 { NavigationLink("Tout l'historique") { SportHistoryView(items: items) } }
                }

                let records = PersonalRecords.all(results)
                if !records.isEmpty {
                    Section("Records par série") {
                        ForEach(records.prefix(8)) { record in
                            let exercise = ExerciseLibrary.exercise(record.exerciseID)
                            HStack(spacing: 12) {
                                ExerciseFigure(exerciseID: record.exerciseID, color: Theme.mind, isAnimated: false).frame(width: 44)
                                VStack(alignment: .leading) {
                                    Text(exercise?.name ?? record.exerciseID)
                                    Text(record.date.formatted(.dateTime.day().month(.wide).locale(.french))).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(record.value) \(exercise?.unit ?? "")").font(.system(.headline, design: .rounded)).foregroundStyle(Theme.mind)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if !adjustments.isEmpty {
                    Section("Progression") { ForEach(adjustments.prefix(20)) { AdjustmentRow(entry: $0) } }
                }
            }
            .navigationTitle("Séances")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Nouvelle séance", systemImage: "plus") { edited = WorkoutPlan(name: "", rounds: 3, steps: []) }
                }
            }
            .sheet(item: $edited) { plan in PlanEditor(plan: plan) { save($0) } }
        }
    }

    private var programLabel: some View {
        let run = model.settings.currentProgram
        let current = run.flatMap { TrainingProgram.week(on: .now, start: $0.start, goal: $0.goal) }
        return VStack(alignment: .leading, spacing: 4) {
            TileTitle(run.map { "Programme \($0.goal.title.lowercased())" } ?? "Programme de 8 semaines", symbol: "flag.checkered", color: Theme.load)
            Group {
                if let current {
                    Text("Semaine \(current.number) sur 8 : \(current.title)")
                    ProgressView(value: Double(current.number), total: 8).tint(Theme.load)
                } else if let run, run.start > .now {
                    Text("Commence le \(run.start.formatted(.dateTime.day().month(.wide).locale(.french)))")
                } else {
                    Text(run == nil ? "Reprise, force, cardio ou souplesse" : "Terminé, bravo ! Vois ton avant / après")
                }
            }
            .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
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

private struct WeekPlanRow: View {
    let week: [PlannedDay]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(week) { day in
                let isToday = Calendar.betterLife.isDateInToday(day.date)
                VStack(spacing: 6) {
                    Text(day.date.formatted(.dateTime.weekday(.narrow).locale(.french))).font(.caption2.weight(.semibold)).foregroundStyle(isToday ? .primary : .secondary)
                    ZStack {
                        Circle().fill(day.isDone ? AnyShapeStyle(Theme.load.gradient) : AnyShapeStyle(.white.opacity(0.06)))
                        if day.isDone {
                            Image(systemName: "checkmark").font(.footnote.weight(.heavy)).foregroundStyle(.black)
                        } else if day.plan != nil {
                            Circle().strokeBorder(Theme.load, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                        }
                    }
                    .frame(width: 34, height: 34)
                    Circle().fill(isToday ? Color.white : .clear).frame(width: 4, height: 4)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(.french)))
                .accessibilityValue(day.isDone ? "séance faite" : day.plan.map { "prévu : \($0.name)" } ?? "repos")
            }
        }
        .padding(.vertical, 4)
    }
}

private struct PlanRow: View {
    let plan: WorkoutPlan
    var body: some View {
        HStack(spacing: 12) {
            ExerciseFigure(exerciseID: plan.steps.first?.exerciseID ?? "march", isAnimated: false).frame(width: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.name).font(.system(.headline, design: .rounded))
                Text("\(plan.rounds) tour\(plan.rounds > 1 ? "s" : "") · \(plan.steps.count) exercice\(plan.steps.count > 1 ? "s" : "") · env. \(plan.estimatedMinutes) min")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct AdjustmentRow: View {
    let entry: ProgressionEntry
    var body: some View {
        let exercise = ExerciseLibrary.exercise(entry.exerciseID)
        let harder = entry.newExerciseID.flatMap(ExerciseLibrary.exercise)
        let isUp = harder != nil || entry.to > entry.from
        HStack {
            Image(systemName: harder != nil ? "star.circle.fill" : isUp ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                .foregroundStyle(harder != nil ? Theme.mind : isUp ? Theme.load : Theme.recovery)
            VStack(alignment: .leading) {
                if let harder {
                    Text("\(exercise?.name ?? entry.exerciseID) maîtrisé : place à \(harder.name)")
                } else {
                    Text("\(exercise?.name ?? entry.exerciseID) : \(entry.from) puis \(entry.to) \(exercise?.unit ?? "")")
                }
                Text("\(entry.planName) · \(entry.date.formatted(.dateTime.day().month().locale(.french)))").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Une séance de Santé, avec son détail si elle a été faite dans BetterLife.
struct HistoryItem: Identifiable {
    let session: SportSession
    let result: WorkoutResult?
    var id: UUID { session.id }

    static func merge(sessions: [SportSession], results: [WorkoutResult]) -> [HistoryItem] {
        let byID = Dictionary(results.compactMap { result in result.healthKitID.map { ($0, result) } }, uniquingKeysWith: { $1 })
        let known = Set(sessions.map(\.id))
        let items = sessions.map { session in
            var session = session
            let result = byID[session.id]
            if let result { session.name = result.planName }
            return HistoryItem(session: session, result: result)
        }
        // Séances faites sans accès à Santé : elles n'existent que dans BetterLife.
        let ours = results.filter { $0.healthKitID.map { !known.contains($0) } ?? true }.map { result in
            HistoryItem(session: SportSession(id: result.id, date: result.date, minutes: result.durationSeconds / 60, name: result.planName,
                                              symbol: "figure.strengthtraining.functional", calories: nil), result: result)
        }
        return (items + ours).sorted { $0.session.date > $1.session.date }
    }
}

struct HistoryRow: View {
    let item: HistoryItem

    var body: some View {
        if let result = item.result { NavigationLink { WorkoutLogView(result: result) } label: { label } } else { label }
    }

    private var label: some View {
        let session = item.session
        let details = [session.date.formatted(.dateTime.weekday().day().month().locale(.french)), "\(max(1, session.minutes).french()) min",
                       session.calories.map { "\($0.french()) kcal" }, item.result.map { "ressenti \($0.feeling)/5" }].compactMap { $0 }
        return HStack(spacing: 12) {
            Image(systemName: session.symbol).font(.title3).foregroundStyle(Theme.load).frame(width: 36, height: 36).background(Theme.load.opacity(0.15), in: .circle)
            VStack(alignment: .leading) {
                Text(session.name)
                Text(details.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct SportHistoryView: View {
    let items: [HistoryItem]
    @State private var sport: String?

    var body: some View {
        // Par activité : le nom d'une séance BetterLife ne doit pas créer une catégorie.
        func category(_ item: HistoryItem) -> String { item.result == nil ? item.session.name : "Renforcement" }
        let sports = Dictionary(grouping: items, by: category).sorted { ($0.value.count, $1.key) > ($1.value.count, $0.key) }
        let shown = items.filter { sport == nil || category($0) == sport }
        let months = Dictionary(grouping: shown) { Calendar.betterLife.dateInterval(of: .month, for: $0.session.date)?.start ?? $0.session.date }
        return ThemedList(glow: Theme.load) {
            Section {
                HStack {
                    Stat(title: "Séances", value: "\(shown.count)", color: Theme.load)
                    Stat(title: "Temps total", value: (shown.reduce(0) { $0 + $1.session.minutes } / 60).hoursText)
                }
                Picker("Sport", selection: $sport) {
                    Text("Tous").tag(String?.none)
                    ForEach(sports, id: \.key) { Text("\($0.key) (\($0.value.count))").tag(Optional($0.key)) }
                }
            }
            ForEach(months.sorted { $0.key > $1.key }, id: \.key) { month, items in
                Section(month.formatted(.dateTime.month(.wide).year().locale(.french)).capitalized) { ForEach(items) { HistoryRow(item: $0) } }
            }
        }
        .navigationTitle("Historique")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WorkoutLogView: View {
    let result: WorkoutResult
    @Query private var logs: [WorkoutLog]

    var body: some View {
        let beaten = PersonalRecords.beaten(by: result, previous: logs.compactMap(\.result))
        ThemedList(glow: Theme.load) {
            if !beaten.isEmpty { Section("Records battus") { ForEach(beaten) { RecordLabel(record: $0) } } }
            Section {
                ForEach(result.steps) { step in
                    let exercise = ExerciseLibrary.exercise(step.exerciseID)
                    LabeledContent {
                        Text("\(step.done)/\(step.target)").monospacedDigit().foregroundStyle(step.done >= step.target ? Theme.load : Theme.mind)
                    } label: {
                        Text(exercise?.name ?? step.exerciseID)
                        Text("Tour \(step.round)")
                    }
                }
            }
        }
        .navigationTitle(result.planName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RecordLabel: View {
    let record: PersonalRecord
    var body: some View {
        let exercise = ExerciseLibrary.exercise(record.exerciseID)
        Label("\(exercise?.name ?? record.exerciseID) : \(record.value) \(exercise?.unit ?? "")", systemImage: "trophy.fill").foregroundStyle(Theme.mind)
    }
}
