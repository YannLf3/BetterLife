#if os(iOS) || os(watchOS)
import Foundation
import HealthKit
import Observation

/// Déroule une séance guidée et l'enregistre dans Santé. Partagé par l'iPhone et la montre.
@MainActor @Observable
public final class WorkoutManager: NSObject {
    public static let shared = WorkoutManager()

    public enum Stage: Sendable { case idle, running, saving, summary }

    public private(set) var stage = Stage.idle
    public private(set) var plan: WorkoutPlan?
    public private(set) var phases: [WorkoutPlan.Phase] = []
    public private(set) var index = 0
    public private(set) var isPaused = false
    /// Secondes restantes pour une phase minutée.
    public private(set) var remaining: Int?
    public private(set) var heartRate: Double?
    public private(set) var calories = 0.0
    public private(set) var savedInHealth = false
    public var results: [StepResult] = []
    public var isVoiceEnabled = true

    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var phaseEnd: Date?
    @ObservationIgnored private var pausedRemaining: TimeInterval?
    @ObservationIgnored private var startDate = Date.now
    @ObservationIgnored private var pauseStart: Date?
    @ObservationIgnored private var pausedTotal: TimeInterval = 0
    @ObservationIgnored private var duration: TimeInterval = 0
    @ObservationIgnored private var workoutID: UUID?
    /// Mode démo : rien n'est écrit dans Santé.
    @ObservationIgnored public var isDemo: () -> Bool = { false }
    /// Appelé quand l'utilisateur enregistre le résumé.
    @ObservationIgnored public var onFinish: (WorkoutResult) -> Void = { _ in }
    @ObservationIgnored private let speaker = Speaker()

    public var phase: WorkoutPlan.Phase? { phases.indices.contains(index) ? phases[index] : nil }

    public var nextExercise: WorkoutStep? {
        phases.dropFirst(index + 1).lazy.compactMap { if case .exercise(let step) = $0.kind { step } else { nil } }.first
    }

    // MARK: Déroulé

    public func start(_ plan: WorkoutPlan, voice: Bool) async {
        guard stage == .idle, !plan.phases.isEmpty else { return }
        self.plan = plan
        phases = plan.phases
        index = 0
        results = []
        isPaused = false
        isVoiceEnabled = voice
        heartRate = nil
        calories = 0
        pausedTotal = 0
        pauseStart = nil
        workoutID = nil
        savedInHealth = false
        startDate = .now
        stage = .running
        await startHealthSession()
        guard stage == .running else { return }
        Haptics.play(.start)
        beginPhase()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func beginPhase() {
        guard let phase else { return }
        phaseEnd = phase.duration.map { Date.now.addingTimeInterval(Double($0)) }
        remaining = phase.duration
        switch phase.kind {
        case .exercise(let step):
            let name = step.exercise?.name ?? ""
            announce("\(name), \(step.target) \(step.exercise?.unit ?? "")")
        case .rest(let seconds):
            let next = nextExercise?.exercise.map { " Ensuite : \($0.name)." } ?? ""
            announce("Repos, \(seconds) secondes.\(next)")
        }
    }

    private func announce(_ text: String) { if isVoiceEnabled { speaker.say(text) } }

    private func tick() {
        guard stage == .running, !isPaused, let phaseEnd else { return }
        let left = max(0, Int(phaseEnd.timeIntervalSinceNow.rounded(.up)))
        guard left != remaining else { return }
        remaining = left
        if left == 0 { advance(completed: true) } else if left <= 3 { Haptics.play(.click) }
    }

    /// - `completed` : « Fait » ou minuteur terminé. Sinon l'étape est passée.
    public func advance(completed: Bool) {
        guard stage == .running, let phase else { return }
        // L'échauffement et le retour au calme ne comptent pas dans les résultats.
        if phase.section == .main, case .exercise(let step) = phase.kind {
            // Exercice minuté passé avant la fin : on garde le temps réellement tenu.
            let done = completed ? step.target : phase.duration == nil ? 0 : max(0, step.target - (remaining ?? step.target))
            results.append(StepResult(stepID: step.id, exerciseID: step.exerciseID, round: phase.round, target: step.target, done: done))
        }
        if isPaused { togglePause() }
        index += 1
        if index >= phases.count {
            Task { await finish() }
        } else {
            Haptics.play(phases[index].isRest ? .stop : .start)
            beginPhase()
        }
    }

    /// Saute tout l'échauffement (ou le retour au calme).
    public func skipSection() {
        guard stage == .running, let section = phase?.section, section != .main else { return }
        if isPaused { togglePause() }
        index = phases[index...].firstIndex { $0.section != section } ?? phases.count
        if index >= phases.count {
            Task { await finish() }
        } else {
            Haptics.play(.start)
            beginPhase()
        }
    }

    public func togglePause() {
        guard stage == .running else { return }
        isPaused.toggle()
        if isPaused {
            pauseStart = .now
            pausedRemaining = phaseEnd?.timeIntervalSinceNow
            speaker.stop()
            session?.pause()
        } else {
            if let pauseStart { pausedTotal += Date.now.timeIntervalSince(pauseStart) }
            pauseStart = nil
            if let pausedRemaining { phaseEnd = Date.now.addingTimeInterval(pausedRemaining) }
            pausedRemaining = nil
            session?.resume()
        }
    }

    public func finish() async {
        guard stage == .running else { return }
        stage = .saving
        ticker?.cancel()
        ticker = nil
        phaseEnd = nil
        if let pauseStart { pausedTotal += Date.now.timeIntervalSince(pauseStart) }
        duration = max(0, Date.now.timeIntervalSince(startDate) - pausedTotal)
        fillMissingRounds()
        Haptics.play(.success)
        if isVoiceEnabled, index >= phases.count { speaker.say("Séance terminée, bravo !") }
        await endHealthSession(discard: results.allSatisfy { $0.done == 0 })
        if results.allSatisfy({ $0.done == 0 }) { reset() } else { stage = .summary }
    }

    /// Arrêt anticipé : les tours manquants d'un exercice commencé comptent 0.
    /// Un exercice jamais atteint est ignoré, il ne dit rien sur le niveau.
    private func fillMissingRounds() {
        let started = Set(results.map(\.stepID))
        for phase in phases.dropFirst(index) {
            if case .exercise(let step) = phase.kind, started.contains(step.id) {
                results.append(StepResult(stepID: step.id, exerciseID: step.exerciseID, round: phase.round, target: step.target, done: 0))
            }
        }
    }

    public func saveSummary(feeling: Int) {
        guard stage == .summary, let plan else { return }
        onFinish(WorkoutResult(date: startDate, planID: plan.id, planName: plan.name, durationSeconds: duration,
                               steps: results, feeling: feeling, healthKitID: workoutID))
        Haptics.play(.success)
        reset()
    }

    private func reset() {
        stage = .idle
        plan = nil
        phases = []
        index = 0
        remaining = nil
    }

    // MARK: Santé

    /// Pas de séance en direct (possible sur iPhone) : on l'enregistre une fois terminée.
    private func saveWithoutSession() async {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .functionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: HealthKitService.shared.store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
            try await builder.endCollection(at: startDate.addingTimeInterval(duration))
            workoutID = try await builder.finishWorkout()?.uuid
            savedInHealth = workoutID != nil
        } catch { savedInHealth = false }
    }

    /// La séance reste faisable si Santé refuse : elle n'y sera simplement pas enregistrée.
    private func startHealthSession() async {
        guard !isDemo() else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .functionalStrengthTraining
        configuration.locationType = .indoor
        do {
            let store = HealthKitService.shared.store
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            builder.delegate = self
            self.session = session
            self.builder = builder
            session.startActivity(with: startDate)
            try await builder.beginCollection(at: startDate)
        } catch {
            session?.end()
            session = nil
            builder = nil
        }
    }

    private func endHealthSession(discard: Bool) async {
        defer {
            session = nil
            builder = nil
        }
        guard let session, let builder else {
            if !discard, !isDemo() { await saveWithoutSession() }
            return
        }
        session.end()
        if discard { return builder.discardWorkout() }
        do {
            try await builder.endCollection(at: .now)
            workoutID = try await builder.finishWorkout()?.uuid
            savedInHealth = workoutID != nil
        } catch {
            savedInHealth = false
        }
    }
}

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    public nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    public nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let bpm = workoutBuilder.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?
            .doubleValue(for: .count().unitDivided(by: .minute()))
        let energy = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        Task { @MainActor in
            if let bpm { self.heartRate = bpm }
            if let energy { self.calories = energy }
        }
    }
}
#endif
