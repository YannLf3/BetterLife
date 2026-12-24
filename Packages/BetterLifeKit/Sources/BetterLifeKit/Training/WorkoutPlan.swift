import Foundation

public struct WorkoutStep: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var exerciseID: String
    /// Répétitions ou secondes, selon l'exercice.
    public var target: Int
    public var restSeconds: Int

    public init(id: UUID = UUID(), exerciseID: String, target: Int, restSeconds: Int = 45) {
        self.id = id
        self.exerciseID = exerciseID
        self.target = target
        self.restSeconds = restSeconds
    }

    public var exercise: Exercise? { ExerciseLibrary.exercise(exerciseID) }

    public var targetText: String {
        exercise?.kind == .duration ? "\(target) s" : "\(target) reps"
    }
}

/// Séance, sous forme transportable (montre, export). L'iPhone la stocke dans `WorkoutTemplate`.
public struct WorkoutPlan: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var rounds: Int
    public var steps: [WorkoutStep]
    /// Échauffement et retour au calme. `nil` = oui.
    public var hasWarmup: Bool?

    public init(id: UUID = UUID(), name: String, rounds: Int, steps: [WorkoutStep], hasWarmup: Bool? = nil) {
        self.id = id
        self.name = name
        self.rounds = rounds
        self.steps = steps
        self.hasWarmup = hasWarmup
    }

    /// Une phase du lecteur de séance : un exercice ou un repos.
    public struct Phase: Hashable, Sendable {
        public enum Kind: Hashable, Sendable {
            case exercise(WorkoutStep)
            case rest(seconds: Int)
        }
        public enum Section: Hashable, Sendable { case warmup, main, cooldown }
        public var kind: Kind
        public var round: Int
        public var section = Section.main

        public var isRest: Bool { if case .rest = kind { true } else { false } }

        /// Durée imposée, ou `nil` si l'utilisateur valide lui-même (répétitions).
        public var duration: Int? {
            switch kind {
            case .rest(let seconds): seconds
            case .exercise(let step): step.exercise?.kind == .duration ? step.target : nil
            }
        }
    }

    /// Déroulé complet, tour par tour, sans repos après le dernier exercice.
    public var phases: [Phase] {
        var result: [Phase] = []
        let valid = steps.filter { $0.exercise != nil && $0.target > 0 }
        for round in 1...max(1, rounds) {
            for step in valid {
                result.append(Phase(kind: .exercise(step), round: round))
                if step.restSeconds > 0 { result.append(Phase(kind: .rest(seconds: step.restSeconds), round: round)) }
            }
        }
        if case .rest = result.last?.kind { result.removeLast() }
        guard hasWarmup ?? true, !result.isEmpty else { return result }
        return Self.warmup.map { Phase(kind: .exercise($0), round: 1, section: .warmup) } + result
            + Self.cooldown.map { Phase(kind: .exercise($0), round: rounds, section: .cooldown) }
    }

    private static let warmup = [("march", 40), ("arm-circles", 30), ("good-morning", 30)].map(fixedStep)
    private static let cooldown = [("forward-fold", 30), ("quad-stretch", 40), ("child-pose", 40)].map(fixedStep)
    private static func fixedStep(_ exercise: (String, Int)) -> WorkoutStep {
        WorkoutStep(exerciseID: exercise.0, target: exercise.1, restSeconds: 0)
    }

    /// Estimation : 3 s par répétition.
    public var estimatedMinutes: Int {
        let seconds = phases.reduce(0) { total, phase in
            if let duration = phase.duration { return total + duration }
            if case .exercise(let step) = phase.kind { return total + step.target * 3 }
            return total
        }
        return max(1, Int((Double(seconds) / 60).rounded()))
    }
}

/// Séances fournies au départ. Identifiants fixes : iPhone et montre parlent des mêmes.
public enum DefaultPlans {
    public static let all: [WorkoutPlan] = [
        plan(1, "Reprise en douceur", rounds: 2, [("squat", 10, 45), ("knee-pushup", 6, 45), ("glute-bridge", 10, 45), ("plank", 20, 60)]),
        plan(2, "Corps entier", rounds: 3, [("squat", 12, 45), ("pushup", 6, 60), ("lunge", 10, 45), ("plank", 30, 60)]),
        plan(3, "Cardio court", rounds: 3, [("jumping-jack", 30, 20), ("high-knees", 20, 30), ("mountain-climber", 20, 30), ("squat", 10, 60)])
    ]

    /// Séances des programmes, ajoutées seulement quand on choisit l'objectif.
    public static let library: [WorkoutPlan] = all + [
        plan(4, "Force du bas du corps", rounds: 3, [("squat", 12, 60), ("lunge", 12, 60), ("single-leg-bridge", 8, 60), ("chair", 30, 75)]),
        plan(5, "Force du haut du corps", rounds: 3, [("pushup", 8, 75), ("dips", 8, 75), ("superman", 12, 45), ("side-plank", 20, 60)]),
        plan(6, "Cardio long", rounds: 3, [("jumping-jack", 40, 20), ("mountain-climber", 24, 30), ("high-knees", 30, 30), ("squat", 15, 60)]),
        plan(7, "Souplesse", rounds: 2, [("arm-circles", 30, 10), ("good-morning", 30, 10), ("forward-fold", 40, 10), ("quad-stretch", 40, 10), ("child-pose", 45, 15)], hasWarmup: false)
    ]

    private static func plan(_ number: Int, _ name: String, rounds: Int, _ steps: [(String, Int, Int)], hasWarmup: Bool? = nil) -> WorkoutPlan {
        WorkoutPlan(id: uuid(number, 0), name: name, rounds: rounds, steps: steps.enumerated().map { index, step in
            WorkoutStep(id: uuid(number, index + 1), exerciseID: step.0, target: step.1, restSeconds: step.2)
        }, hasWarmup: hasWarmup)
    }

    private static func uuid(_ plan: Int, _ step: Int) -> UUID {
        UUID(uuidString: String(format: "B377E411-0000-4000-8000-%06d%06d", plan, step))!
    }
}
