import BetterLifeKit
import Foundation
import HealthKit
import Observation
import WatchKit

/// Déroule une séance guidée et l'enregistre dans Santé.
@Observable
final class WorkoutManager: NSObject {
    static let shared = WorkoutManager()

    enum Stage { case idle, running, saving, summary }

    private(set) var stage = Stage.idle
    private(set) var plan: WorkoutPlan?
    private(set) var phases: [WorkoutPlan.Phase] = []
    private(set) var index = 0
    private(set) var isPaused = false
    /// Secondes restantes pour une phase minutée.
    private(set) var remaining: Int?
    private(set) var heartRate: Double?
    private(set) var calories = 0.0
    private(set) var savedInHealth = false
    var results: [StepResult] = []
    var isVoiceEnabled = true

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
    @ObservationIgnored private let speaker = Speaker()

    var phase: WorkoutPlan.Phase? { phases.indices.contains(index) ? phases[index] : nil }

    var nextExercise: WorkoutStep? {
        phases.dropFirst(index + 1).lazy.compactMap { if case .exercise(let step) = $0.kind { step } else { nil } }.first
    }

    // MARK: Déroulé

    func start(_ plan: WorkoutPlan, voice: Bool) async {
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
        WKInterfaceDevice.current().play(.start)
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
        if left == 0 { advance(completed: true) } else if left <= 3 { WKInterfaceDevice.current().play(.click) }
    }

    /// - `completed` : « Fait » ou minuteur terminé. Sinon l'étape est passée.
    func advance(completed: Bool) {
        guard stage == .running, let phase else { return }
        if case .exercise(let step) = phase.kind {
            // Exercice minuté passé avant la fin : on garde le temps réellement tenu.
            let done = completed ? step.target : phase.duration == nil ? 0 : max(0, step.target - (remaining ?? step.target))
            results.append(StepResult(stepID: step.id, exerciseID: step.exerciseID, round: phase.round, target: step.target, done: done))
        }
        if isPaused { togglePause() }
        index += 1
        if index >= phases.count {
            Task { await finish() }
        } else {
            WKInterfaceDevice.current().play(phases[index].isRest ? .stop : .start)
            beginPhase()
        }
    }

    func togglePause() {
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

    func finish() async {
        guard stage == .running else { return }
        stage = .saving
        ticker?.cancel()
        ticker = nil
        phaseEnd = nil
        if let pauseStart { pausedTotal += Date.now.timeIntervalSince(pauseStart) }
        duration = max(0, Date.now.timeIntervalSince(startDate) - pausedTotal)
        fillMissingRounds()
        WKInterfaceDevice.current().play(.success)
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

    func saveSummary(feeling: Int) {
        guard stage == .summary, let plan else { return }
        WatchModel.shared.send(.workout(WorkoutResult(date: startDate, planID: plan.id, planName: plan.name, durationSeconds: duration,
                                                      steps: results, feeling: feeling, healthKitID: workoutID)))
        WKInterfaceDevice.current().play(.success)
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

    /// La séance reste faisable si Santé refuse : elle n'y sera simplement pas enregistrée.
    private func startHealthSession() async {
        guard !WatchModel.shared.payload.isDemo else { return }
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
        guard let session, let builder else { return }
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
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let bpm = workoutBuilder.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?
            .doubleValue(for: .count().unitDivided(by: .minute()))
        let energy = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        Task { @MainActor in
            if let bpm { self.heartRate = bpm }
            if let energy { self.calories = energy }
        }
    }
}

extension WorkoutPlan.Phase {
    var isRest: Bool { if case .rest = kind { true } else { false } }
}
