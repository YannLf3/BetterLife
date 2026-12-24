import BetterLifeKit
import SwiftUI

struct WatchRootView: View {
    enum Page: String { case score, workouts, water, mind, habits }

    @Environment(WatchModel.self) private var model
    @Environment(WorkoutManager.self) private var workout
    @State private var page = Page.score

    var body: some View {
        @Bindable var model = model
        Group {
            switch workout.stage {
            case .idle:
                TabView(selection: $page) {
                    ScorePage().tag(Page.score)
                    WorkoutsPage().tag(Page.workouts)
                    WaterPage().tag(Page.water)
                    MindPage().tag(Page.mind)
                    HabitsPage().tag(Page.habits)
                }
                .tabViewStyle(.verticalPage)
            case .running: WorkoutPlayerView()
            case .saving: ProgressView("Enregistrement…")
            case .summary: WorkoutSummaryView()
            }
        }
        .alert(model.errorMessage ?? "", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        }
        .onOpenURL { _ in page = .score }
        #if DEBUG
        .onAppear {
            // Tests d'interface : ouvre directement une page.
            if let name = UserDefaults.standard.string(forKey: "page"), let start = Page(rawValue: name) { page = start }
            if UserDefaults.standard.bool(forKey: "startWorkout"), workout.stage == .idle {
                Task { await workout.start(DefaultPlans.all[0], voice: false) }
            }
        }
        #endif
    }
}

struct ScorePage: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                if let snapshot = model.payload.snapshot {
                    VStack(spacing: 10) {
                        ScoreBloom(score: snapshot.score).frame(width: 128, height: 128)
                        let caption = snapshot.caption(at: .now)
                        if !caption.isEmpty { Text(caption).font(.caption2).foregroundStyle(Theme.mind) }
                        if let title = model.payload.coachTitle {
                            Label(title, systemImage: "sparkle").font(.system(.footnote, design: .rounded, weight: .bold)).foregroundStyle(Theme.load)
                        }
                        Text(snapshot.score.explanation).font(.footnote).multilineTextAlignment(.center)
                        ForEach(SubscoreKind.allCases) { kind in
                            let value = snapshot.score.subscores[kind]
                            HStack {
                                Image(systemName: kind.symbol).foregroundStyle(kind.color).frame(width: 24)
                                Text(kind.title)
                                Spacer()
                                Text(value.map { "\(Int($0.rounded()))" } ?? "–").monospacedDigit()
                            }
                            .font(.footnote)
                            .accessibilityElement(children: .combine)
                        }
                    }
                } else {
                    ContentUnavailableView("Pas encore de score", systemImage: "iphone", description: Text("Ouvre BetterLife sur ton iPhone."))
                }
            }
            .navigationTitle("Forme")
        }
    }
}

struct WorkoutsPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(WorkoutManager.self) private var workout

    var body: some View {
        NavigationStack {
            List {
                if let plan = model.payload.suggestedPlan, !plan.phases.isEmpty { Section("Conseillée") { row(plan) } }
                Section("Toutes") { ForEach(model.payload.templates.filter { !$0.phases.isEmpty }) { row($0) } }
            }
            .overlay { if model.payload.templates.isEmpty { Text("Crée une séance sur ton iPhone.").multilineTextAlignment(.center) } }
            .navigationTitle("Séances")
        }
    }
}

private extension WorkoutsPage {
    func row(_ plan: WorkoutPlan) -> some View {
        Button { Task { await workout.start(plan, voice: model.payload.voiceEnabled) } } label: {
            HStack {
                ExerciseFigure(exerciseID: plan.steps.first?.exerciseID ?? "march", isAnimated: false).frame(width: 36)
                VStack(alignment: .leading) {
                    Text(plan.name).font(.system(.headline, design: .rounded))
                    Text("\(plan.rounds) tour\(plan.rounds > 1 ? "s" : "") · \(plan.estimatedMinutes) min").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct WaterPage: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let goal = model.payload.waterGoalLiters
        NavigationStack {
            VStack(spacing: 8) {
                Gauge(value: min(model.waterToday, goal), in: 0...goal) {
                    Image(systemName: "drop.fill")
                } currentValueLabel: {
                    Text(model.waterToday.french(2))
                }
                .gaugeStyle(.accessoryCircular)
                .tint(Theme.water)
                .scaleEffect(1.25)
                .padding(.vertical, 8)
                .accessibilityLabel("Eau : \(model.waterToday.french(2)) litres sur \(goal.french(2))")
                Text("sur \(goal.french(2)) L").font(.footnote).foregroundStyle(.secondary)
                Button("+25 cl", systemImage: "drop.fill") { Task { await model.addWater(0.25) } }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.water)
                    .accessibilityLabel("Ajouter 25 centilitres d'eau")
            }
            .navigationTitle("Eau")
        }
    }
}

struct HabitsPage: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.payload.habits) { habit in
                    if habit.isBoolean {
                        Toggle(isOn: Binding(get: { habit.isDone }, set: { model.setHabit(habit.id, value: $0 ? habit.goal : 0) })) {
                            Label(habit.name, systemImage: habit.symbol)
                        }
                    } else {
                        let step = max(1, (habit.goal / 4).rounded())
                        Button { model.setHabit(habit.id, value: habit.value + step) } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(habit.name)
                                    Text("\(habit.value.french(1)) / \(habit.goal.french(1)) \(habit.unit)")
                                        .font(.footnote).foregroundStyle(habit.isDone ? Theme.load : .secondary)
                                }
                            } icon: { Image(systemName: habit.symbol) }
                        }
                        .accessibilityHint("Ajoute \(step.french()) \(habit.unit)")
                        .swipeActions { Button("Remettre à zéro", systemImage: "arrow.counterclockwise") { model.setHabit(habit.id, value: 0) } }
                    }
                }
                TextFieldLink(prompt: Text("Ta note")) {
                    Label("Écrire une note", systemImage: "square.and.pencil")
                } onSubmit: { model.addNote($0) }
            }
            .navigationTitle("Habitudes")
        }
    }
}
