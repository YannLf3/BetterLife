import BetterLifeKit
import Foundation
import HealthKit
import Observation
import SwiftData
import WidgetKit

enum AppTab: String { case today, analytics, workouts, habits, settings }

/// État central de l'app iPhone : charge les données, calcule les scores, alimente widgets et montre.
@Observable
final class AppModel {
    static let historyDays = 400

    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    /// L'instance de l'app en cours, pour Siri et Raccourcis.
    static weak var current: AppModel?

    var settings: AppSettings { didSet { settingsChanged(from: oldValue) } }
    private(set) var metrics: [DayMetrics] = []
    private(set) var scores: [DayScore] = []
    private(set) var badgeStats = BadgeStats()
    /// Toutes les séances lues dans Santé, de la plus récente à la plus ancienne.
    private(set) var sessions: [SportSession] = []
    private(set) var week: [PlannedDay] = []
    private(set) var advice: CoachAdvice?
    /// Forme ressentie notée le soir, par jour (1 à 5).
    private(set) var checkIns: [Date: Int] = [:]
    private(set) var insights: [Insight] = []
    private(set) var hasLoaded = false
    /// Bilan fictif, jamais enregistré.
    private(set) var demoReport: String?
    var errorMessage: String?

    var selectedTab = AppTab.today
    var showScoreDetail = false

    let workout = WorkoutManager.shared
    let backup = BackupFolder()
    @ObservationIgnored private let health = HealthKitService.shared
    @ObservationIgnored private let watch = WatchSync()
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var refreshAgain = false
    @ObservationIgnored private var settingsTask: Task<Void, Never>?
    @ObservationIgnored private var isGeneratingReport = false
    @ObservationIgnored private var isObserving = false
    /// Réponses données en mode démo : en mémoire seulement.
    @ObservationIgnored private var demoCheckIns: [Date: Int] = [:]
    /// Tests d'interface : base en mémoire, rien n'est écrit sur le disque.
    @ObservationIgnored private let isUITest: Bool

    var today: DayScore? { scores.last }
    var todayMetrics: DayMetrics? { metrics.last }
    var waterToday: Double { todayMetrics?.waterLiters ?? 0 }
    var scoreByDay: [Date: DayScore] { Dictionary(scores.map { ($0.day, $0) }, uniquingKeysWith: { $1 }) }

    init(inMemory: Bool = false) {
        #if DEBUG
        isUITest = inMemory || ProcessInfo.processInfo.arguments.contains("-uiTest")
        #else
        isUITest = false
        #endif

        var loaded = isUITest ? AppSettings() : SharedStore.load(AppSettings.self, from: .settings) ?? AppSettings()
        if isUITest, !ProcessInfo.processInfo.arguments.contains("-onboarding") {
            loaded.demoMode = true
            loaded.onboardingDone = true
        }
        if isUITest, ProcessInfo.processInfo.arguments.contains("-programDone") {
            loaded.programStart = Calendar.betterLife.day(-63, from: Calendar.betterLife.startOfWeek(for: .now))
        }
        settings = loaded

        do {
            container = try Database.container(inMemory: isUITest)
        } catch {
            // On ne supprime jamais une base illisible : l'app démarre à vide et prévient.
            guard let fallback = try? Database.container(inMemory: true) else { fatalError("SwiftData indisponible : \(error)") }
            container = fallback
            errorMessage = "La base de données n'a pas pu être ouverte. Rien n'a été supprimé, mais ce que tu saisis maintenant ne sera pas conservé."
        }
    }

    // MARK: Cycle de vie

    func start() {
        seedDefaults()
        watch.onEvent = { [weak self] in self?.handle($0) }
        watch.activate()
        workout.isDemo = { [weak self] in self?.settings.demoMode ?? false }
        workout.onFinish = { [weak self] in self?.handle(.workout($0)) }
        startObservingHealth()
    }

    func becameActive() async {
        await workout.recover()
        if settings.onboardingDone, !settings.demoMode {
            // Sans effet visible si tout a déjà été demandé.
            try? await health.requestAuthorization()
        }
        await refresh()
        await generateWeeklyReportIfNeeded()
        await runBackupIfDue()
    }

    func finishOnboarding(demo: Bool) async {
        if !demo {
            do { try await health.requestAuthorization() } catch { errorMessage = "Accès à Santé impossible : \(error.localizedDescription)" }
        }
        _ = await NotificationScheduler.requestAuthorization()
        settings.demoMode = demo
        settings.onboardingDone = true
        startObservingHealth()
        await refresh()
    }

    private func startObservingHealth() {
        guard settings.onboardingDone, !isObserving, !isUITest else { return }
        isObserving = true
        health.observeChanges { [weak self] in await self?.refresh() }
    }

    func seedDefaults() {
        let key = "didSeedDefaults"
        guard isUITest || !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            if try context.fetchCount(FetchDescriptor<WorkoutTemplate>()) == 0 {
                for (index, plan) in DefaultPlans.all.enumerated() { context.insert(WorkoutTemplate(plan, order: index)) }
            }
            if try context.fetchCount(FetchDescriptor<Habit>()) == 0 {
                context.insert(Habit(name: "Lecture", symbol: "book.fill", isBoolean: false, goal: 20, unit: "min"))
            }
            try context.save()
            if !isUITest { UserDefaults.standard.set(true, forKey: key) }
        } catch { report(error) }
    }

    // MARK: Données

    /// Relit Santé puis recalcule. Les appels simultanés sont regroupés.
    func refresh() async {
        guard settings.onboardingDone else { return }
        if let refreshTask {
            refreshAgain = true
            return await refreshTask.value
        }
        let task = Task {
            repeat {
                refreshAgain = false
                await loadMetrics()
            } while refreshAgain
        }
        refreshTask = task
        await task.value
        refreshTask = nil
    }

    private func loadMetrics() async {
        let demo = settings.demoMode
        do {
            if demo {
                metrics = DemoData.history(days: Self.historyDays)
                sessions = DemoData.sessions(for: metrics)
                badgeStats.workoutDates = metrics.filter { $0.workoutCount > 0 }.map(\.day)
                badgeStats.waterGoalDays = metrics.filter { ($0.waterLiters ?? 0) >= settings.waterGoalLiters }.map(\.day)
            } else {
                let feelings = try context.fetch(FetchDescriptor<WorkoutLog>()).compactMap(\.result)
                    .reduce(into: [UUID: Int]()) { if let id = $1.healthKitID { $0[id] = $1.feeling } }
                await savePendingWater()
                let history = try await health.history(days: Self.historyDays, feelings: feelings)
                let start = Calendar.betterLife.startOfDay(for: settings.startDate)
                let allSessions = try await health.workouts(since: Calendar.betterLife.day(1 - Self.historyDays, from: .now)).map(SportSession.init)
                let workouts = allSessions.map(\.date).filter { $0 >= start }
                let water = try await health.waterByDay(since: start)
                // Le mode démo a pu être activé pendant la lecture.
                guard !settings.demoMode else { refreshAgain = true; return }
                metrics = history
                sessions = allSessions.reversed()
                badgeStats.workoutDates = workouts
                badgeStats.waterGoalDays = water.filter { $0.value >= settings.waterGoalLiters }.map(\.key)
            }
            hasLoaded = true
            recompute()
        } catch {
            // Santé est chiffrée quand l'iPhone est verrouillé : on garde le dernier score connu.
            if (error as? HKError)?.code != .errorDatabaseInaccessible { report(error) }
        }
    }

    /// Recalcule scores, widgets, montre, badges et rappels sans relire Santé.
    func recompute() {
        guard hasLoaded else { return }
        do {
            try applyHabits()
            scores = ScoreEngine.scores(history: metrics, sleepGoal: settings.sleepGoalHours, weights: settings.weights)
            try updateCoach()
            try updateCheckIns()
            insights = InsightEngine.insights(metrics)
            if settings.demoMode {
                let calendar = Calendar.betterLife
                demoReport = RuleBasedReport.text(for: recap(weekStart: calendar.day(-7, from: calendar.startOfWeek(for: .now))))
            } else {
                try persistScores()
                try persistBadges()
            }
        } catch { report(error) }
        publish()
    }

    private func updateCheckIns() throws {
        if settings.demoMode {
            checkIns = DemoData.checkIns(for: scores).merging(demoCheckIns) { $1 }
        } else {
            checkIns = Dictionary(try context.fetch(FetchDescriptor<CheckIn>()).map { ($0.day, $0.value) }, uniquingKeysWith: { $1 })
        }
    }

    private func updateCoach() throws {
        let plans = try context.fetch(FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.order)])).map(\.plan)
        // Une séance sans trace dans Santé (accès refusé) compte aussi.
        let logs = try context.fetch(FetchDescriptor<WorkoutLog>()).map(\.date)
        week = WeekPlanner.week(of: .now, settings: settings, plans: plans, workoutDates: sessions.prefix(60).map(\.date) + logs)
        let shortest = plans.min { $0.estimatedMinutes < $1.estimatedMinutes }
        advice = Coach.advice(score: today, today: week.first { Calendar.betterLife.isDateInToday($0.date) }, lightPlan: shortest)
    }

    private func applyHabits() throws {
        guard !settings.demoMode else {
            badgeStats.perfectHabitDays = metrics.filter { $0.habitCompletion == 1 }.map(\.day)
            badgeStats.habitsCompleted = badgeStats.perfectHabitDays.count
            return
        }
        let habits = try context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.isActive }))
        let goals = Dictionary(habits.map { ($0.id, $0.goal) }, uniquingKeysWith: { $1 })
        let done = try context.fetch(FetchDescriptor<HabitLog>()).filter { log in goals[log.habitID].map { log.value >= $0 } ?? false }
        let countByDay = Dictionary(grouping: done, by: \.day).mapValues(\.count)
        // Avant la première habitude tenue, « 0 % » n'aurait pas de sens.
        let first = countByDay.keys.min()
        for index in metrics.indices {
            let day = metrics[index].day
            metrics[index].habitCompletion = first.map { day >= $0 } == true && !habits.isEmpty
                ? Double(countByDay[day] ?? 0) / Double(habits.count) : nil
        }
        badgeStats.perfectHabitDays = countByDay.filter { !habits.isEmpty && $0.value >= habits.count }.map(\.key)
        badgeStats.habitsCompleted = done.count
    }

    private func persistScores() throws {
        let existing = Dictionary(try context.fetch(FetchDescriptor<DailyScore>()).map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        for score in scores where score.status != .noData {
            if let stored = existing[score.day] {
                guard stored.score != score else { continue }
                stored.total = score.total
                stored.data = try JSONEncoder().encode(score)
            } else {
                context.insert(DailyScore(score))
            }
        }
        try context.save()
    }

    private func persistBadges() throws {
        let owned = Set(try context.fetch(FetchDescriptor<Badge>()).map(\.id))
        for id in BadgeEngine.earned(badgeStats).subtracting(owned) { context.insert(Badge(id: id)) }
        try context.save()
    }

    /// Widgets, montre et rappels.
    private func publish() {
        guard !isUITest else { return }
        let snapshot = today.map { today in
            ScoreSnapshot(score: today, trend: scores.suffix(7).map { .init(day: $0.day, total: $0.total) }, isDemo: settings.demoMode)
        }
        if let snapshot {
            do { try SharedStore.save(snapshot, to: .snapshot) } catch { report(error) }
        }
        if let day = todayMetrics?.day {
            try? SharedStore.save(WaterSnapshot(day: day, liters: waterToday, goal: settings.waterGoalLiters, isDemo: settings.demoMode), to: .water)
        }
        WidgetCenter.shared.reloadAllTimelines()
        sendToWatch(snapshot: snapshot)
        let settings = settings
        let reached = waterToday >= settings.waterGoalLiters
        let planned = week.filter { !$0.isDone }.compactMap { day in day.plan.map { (day.date, $0.name) } }
        Task { await NotificationScheduler.reschedule(settings: settings.reminders, waterGoalReached: reached, workouts: planned) }
    }

    private func sendToWatch(snapshot: ScoreSnapshot?) {
        do {
            let day = Calendar.betterLife.startOfDay(for: .now)
            let habits = try context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.isActive }, sortBy: [SortDescriptor(\.order)]))
            let plans = try context.fetch(FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.order)])).map(\.plan)
            var payload = WatchPayload(
                day: day, snapshot: snapshot, templates: plans,
                habits: try habits.map {
                    .init(id: $0.id, name: $0.name, symbol: $0.symbol, isBoolean: $0.isBoolean, goal: $0.goal, unit: $0.unit,
                          value: try habitValue($0.id, day: day))
                },
                waterGoalLiters: settings.waterGoalLiters, voiceEnabled: settings.voiceEnabled, isDemo: settings.demoMode)
            payload.suggestedPlan = advice?.plan
            payload.coachTitle = advice?.title
            payload.checkIn = checkIns[day]
            try watch.send(payload)
        } catch { report(error) }
    }

    private func settingsChanged(from old: AppSettings) {
        guard settings != old else { return }
        if !isUITest {
            do { try SharedStore.save(settings, to: .settings) } catch { report(error) }
        }
        // Les curseurs changent la valeur en continu : on attend une courte pause.
        settingsTask?.cancel()
        let reload = settings.demoMode != old.demoMode || settings.waterGoalLiters != old.waterGoalLiters
        settingsTask = Task {
            try? await Task.sleep(for: .milliseconds(reload ? 0 : 300))
            guard !Task.isCancelled else { return }
            if reload { await refresh() } else { recompute() }
        }
    }

    // MARK: Eau et habitudes

    func addWater(_ liters: Double) async {
        if settings.demoMode {
            guard !metrics.isEmpty else { return }
            metrics[metrics.count - 1].waterLiters = waterToday + liters // en mémoire seulement
            return
        }
        do {
            try await health.addWater(liters: liters)
            await refresh()
        } catch {
            errorMessage = "L'eau n'a pas été enregistrée. Vérifie que BetterLife peut écrire « Eau » dans Santé (Réglages > Santé > Accès aux données)."
        }
    }

    /// Verres ajoutés depuis un widget : on les écrit maintenant dans Santé.
    private func savePendingWater() async {
        guard !isUITest else { return }
        for glass in PendingWater.all() {
            do {
                try await health.addWater(liters: glass.liters, date: glass.date, id: glass.id)
                PendingWater.remove(glass)
            } catch { return } // accès refusé ou iPhone verrouillé : on réessaiera
        }
    }

    // MARK: Mental

    func saveMood(_ entry: MoodEntry) async -> Bool {
        if settings.demoMode {
            guard !metrics.isEmpty else { return false }
            metrics[metrics.count - 1].mood = entry.valence // en mémoire seulement
            metrics[metrics.count - 1].moodLabels = entry.labels
            metrics[metrics.count - 1].moodCauses = entry.causes
            recompute()
            return true
        }
        do {
            try await health.saveMood(entry)
            await refresh()
            return true
        } catch {
            errorMessage = "Humeur non enregistrée. Autorise BetterLife à écrire « État d'esprit » dans Santé (Réglages > Apps > Santé > Accès aux données)."
            return false
        }
    }

    func saveBreathing(start: Date, end: Date) async {
        guard !settings.demoMode, end.timeIntervalSince(start) >= 30 else { return }
        do {
            try await health.saveMindfulSession(start: start, end: end)
            await refresh()
        } catch {
            errorMessage = "Respiration non enregistrée. Autorise BetterLife à écrire « Pleine conscience » dans Santé."
        }
    }

    func sleepSegments(for day: DayMetrics) async -> [SleepSegment] {
        if settings.demoMode { return DemoData.sleepSegments(for: day) }
        return (try? await health.sleepSegments(for: day.day)) ?? []
    }

    /// Forme réellement ressentie, de 1 à 5. Une seule réponse par jour.
    func saveCheckIn(_ value: Int, day: Date = Calendar.betterLife.startOfDay(for: .now)) {
        let value = value.clamped(1...5)
        do {
            if settings.demoMode {
                demoCheckIns[day] = value
            } else {
                context.insert(CheckIn(day: day, value: value)) // jour unique : remplace la réponse précédente
                try context.save()
            }
            recompute()
        } catch { report(error) }
    }

    // MARK: Programme

    /// Démarre un cycle et ajoute ses séances à « Mes séances », pour que leur difficulté progresse.
    func startProgram(_ goal: TrainingGoal, on start: Date) {
        stopProgram()
        do {
            let templates = try context.fetch(FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.order)]))
            let known = Set(templates.map(\.id))
            for (index, plan) in TrainingProgram.plans(goal).filter({ !known.contains($0.id) }).enumerated() {
                context.insert(WorkoutTemplate(plan, order: (templates.last?.order ?? -1) + 1 + index))
            }
            try context.save()
        } catch { return report(error) }
        settings.programGoal = goal
        settings.programStart = Calendar.betterLife.startOfWeek(for: start)
    }

    /// Un cycle d'au moins 4 semaines reste consultable.
    func stopProgram() {
        guard let run = settings.currentProgram else { return }
        if Calendar.betterLife.daysBetween(run.start, .now) >= 28, !settings.pastPrograms.contains(run) { settings.pastPrograms.append(run) }
        settings.programStart = nil
    }

    func review(_ run: ProgramRun) -> ProgramReview? {
        let results = ((try? context.fetch(FetchDescriptor<WorkoutLog>())) ?? []).compactMap(\.result)
        return ProgramReview(run: run, metrics: metrics, results: results, workoutDates: sessions.map(\.date) + results.map(\.date))
    }

    // MARK: Séances

    func startWorkout(_ plan: WorkoutPlan) {
        Task { await workout.start(plan, voice: settings.voiceEnabled) }
    }

    func habitValue(_ id: UUID, day: Date) throws -> Double {
        let key = HabitLog.key(id, day)
        return try context.fetch(FetchDescriptor<HabitLog>(predicate: #Predicate { $0.key == key })).first?.value ?? 0
    }

    func setHabit(_ id: UUID, day: Date = Calendar.betterLife.startOfDay(for: .now), value: Double) {
        do {
            let key = HabitLog.key(id, day)
            if let log = try context.fetch(FetchDescriptor<HabitLog>(predicate: #Predicate { $0.key == key })).first {
                log.value = max(0, value)
            } else {
                context.insert(HabitLog(habitID: id, day: day, value: max(0, value)))
            }
            try context.save()
            recompute()
        } catch { report(error) }
    }

    /// À appeler après une modification faite directement dans une vue.
    func saveChanges() {
        do {
            try context.save()
            recompute()
        } catch { report(error) }
    }

    // MARK: Messages de la montre

    func handle(_ event: WatchEvent) {
        do {
            switch event {
            case .workout(let result):
                try record(result)
                recompute()
                Task { await refresh() }
            case let .habit(id, day, value):
                setHabit(id, day: day, value: value)
            case let .journal(id, date, text):
                context.insert(JournalEntry(id: id, date: date, text: text))
                try context.save()
            case let .checkIn(day, value):
                saveCheckIn(value, day: day)
            }
        } catch { report(error) }
    }

    private func record(_ result: WorkoutResult) throws {
        let id = result.id
        // Un même message peut arriver deux fois : la progression ne doit s'appliquer qu'une fois.
        guard try context.fetchCount(FetchDescriptor<WorkoutLog>(predicate: #Predicate { $0.id == id })) == 0 else { return }
        context.insert(WorkoutLog(result))

        let planID = result.planID
        if let template = try context.fetch(FetchDescriptor<WorkoutTemplate>(predicate: #Predicate { $0.id == planID })).first {
            let increases = try context.fetch(FetchDescriptor<ProgressionEntry>()).filter { $0.to > $0.from }
            let last = Dictionary(increases.map { ($0.exerciseID, $0.date) }, uniquingKeysWith: max)
            let (plan, adjustments) = ProgressionEngine.adjust(plan: template.plan, after: result, lastIncrease: last)
            template.plan = plan
            adjustments.forEach { context.insert(ProgressionEntry($0)) }
        }
        try context.save()
    }

    // MARK: Bilan hebdo

    func recap(weekStart: Date) -> WeeklyRecap {
        WeeklyRecap(weekStart: weekStart, metrics: metrics, scores: scores, workoutGoal: settings.weeklySessionsGoal)
    }

    func generateWeeklyReportIfNeeded() async {
        guard hasLoaded, !settings.demoMode, !isGeneratingReport else { return }
        let calendar = Calendar.betterLife
        let week = calendar.day(-7, from: calendar.startOfWeek(for: .now))
        do {
            guard try context.fetchCount(FetchDescriptor<WeeklyReport>(predicate: #Predicate { $0.weekStart == week })) == 0 else { return }
            let recap = recap(weekStart: week)
            guard recap.hasData else { return }
            isGeneratingReport = true
            defer { isGeneratingReport = false }
            let result = await ReportGenerator.generate(for: recap)
            context.insert(WeeklyReport(weekStart: week, text: result.text, isAI: result.isAI))
            try context.save()
        } catch { report(error) }
    }

    // MARK: Sauvegarde

    func runBackupIfDue(force: Bool = false) async {
        guard settings.onboardingDone, !settings.demoMode, !isUITest, backup.isEnabled, force || AutoBackup.isDue(last: backup.lastDate) else { return }
        do {
            let copy = try Backup(context: context, settings: settings, metrics: []).withoutHealthData()
            await backup.write(try copy.encoded())
            if let warning = backup.lateWarning() { errorMessage = warning }
        } catch { report(error) }
    }

    /// Écrit les deux fichiers d'export et renvoie leurs adresses.
    func exportFiles() throws -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Export")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let date = Date.now.formatted(.iso8601.year().month().day())
        let suffix = settings.demoMode ? "-DEMO" : ""
        let json = folder.appending(path: "BetterLife-\(date)\(suffix).json")
        let csv = folder.appending(path: "BetterLife-\(date)\(suffix).csv")
        try Backup(context: context, settings: settings, metrics: metrics).encoded().write(to: json, options: [.atomic, .completeFileProtection])
        try Data(("\u{FEFF}" + CSVExporter.csv(metrics: metrics, scores: scores)).utf8).write(to: csv, options: [.atomic, .completeFileProtection])
        return [json, csv]
    }

    func importBackup(from url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let backup = try Backup.decode(Data(contentsOf: url))
        try backup.restore(into: context)
        var restored = backup.settings
        restored.demoMode = settings.demoMode
        restored.onboardingDone = settings.onboardingDone
        restored.startDate = min(restored.startDate, settings.startDate)
        settings = restored
        Task { await refresh() }
    }

    private func report(_ error: Error) {
        errorMessage = "Une erreur est survenue : \(error.localizedDescription)"
    }
}
