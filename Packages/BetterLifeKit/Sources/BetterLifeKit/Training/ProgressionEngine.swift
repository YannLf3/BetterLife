import Foundation

/// Résultat d'une étape, pour un tour.
public struct StepResult: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var stepID: UUID
    public var exerciseID: String
    public var round: Int
    public var target: Int
    public var done: Int

    public init(id: UUID = UUID(), stepID: UUID, exerciseID: String, round: Int, target: Int, done: Int) {
        self.id = id
        self.stepID = stepID
        self.exerciseID = exerciseID
        self.round = round
        self.target = target
        self.done = done
    }
}

public struct WorkoutResult: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var date: Date
    public var planID: UUID
    public var planName: String
    public var durationSeconds: Double
    public var steps: [StepResult]
    /// Ressenti de 1 (facile) à 5 (épuisant).
    public var feeling: Int
    public var healthKitID: UUID?

    public init(id: UUID = UUID(), date: Date, planID: UUID, planName: String, durationSeconds: Double,
                steps: [StepResult], feeling: Int, healthKitID: UUID?) {
        self.id = id
        self.date = date
        self.planID = planID
        self.planName = planName
        self.durationSeconds = durationSeconds
        self.steps = steps
        self.feeling = feeling
        self.healthKitID = healthKitID
    }
}

public struct Adjustment: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var date: Date
    public var exerciseID: String
    public var planName: String
    public var from: Int
    public var to: Int
    /// Exercice plus dur qui remplace l'ancien.
    public var newExerciseID: String?

    public init(id: UUID = UUID(), date: Date, exerciseID: String, planName: String, from: Int, to: Int, newExerciseID: String? = nil) {
        self.id = id
        self.date = date
        self.exerciseID = exerciseID
        self.planName = planName
        self.from = from
        self.to = to
        self.newExerciseID = newExerciseID
    }
}

public enum ProgressionEngine {
    /// Ajuste les cibles d'une séance après un entraînement.
    /// - `lastIncrease` : dernière hausse connue par exercice (une seule par semaine).
    public static func adjust(plan: WorkoutPlan, after result: WorkoutResult,
                              lastIncrease: [String: Date]) -> (plan: WorkoutPlan, adjustments: [Adjustment]) {
        var plan = plan
        var adjustments: [Adjustment] = []

        for exerciseID in Set(result.steps.map(\.exerciseID)).sorted() {
            guard let exercise = ExerciseLibrary.exercise(exerciseID) else { continue }
            let sets = result.steps.filter { $0.exerciseID == exerciseID }
            let completed = sets.allSatisfy { $0.done >= $0.target }
            let ratio = Double(sets.reduce(0) { $0 + min($1.done, $1.target) }) / Double(max(1, sets.reduce(0) { $0 + $1.target }))

            let direction: Int
            if completed && result.feeling <= 3 {
                let recent = lastIncrease[exerciseID].map { result.date.timeIntervalSince($0) < 7 * 86_400 } ?? false
                direction = recent ? 0 : 1
            } else if ratio < 0.7 || (!completed && result.feeling == 5) {
                direction = -1
            } else {
                direction = 0 // objectif presque atteint, ou réussi mais dur : on consolide
            }
            guard direction != 0 else { continue }

            for index in plan.steps.indices where plan.steps[index].exerciseID == exerciseID {
                // Si la séance a été modifiée depuis, on ne touche pas à la nouvelle cible.
                let step = plan.steps[index]
                guard sets.contains(where: { $0.stepID == step.id && $0.target == step.target }) else { continue }
                if direction == 1, step.target >= masteredTarget(exercise.kind),
                   let harder = ExerciseLibrary.harder(than: exerciseID),
                   !plan.steps.contains(where: { $0.exerciseID == harder.id }) {
                    plan.steps[index].exerciseID = harder.id
                    plan.steps[index].target = harder.defaultTarget
                    adjustments.append(Adjustment(date: result.date, exerciseID: exerciseID, planName: plan.name,
                                                  from: step.target, to: harder.defaultTarget, newExerciseID: harder.id))
                    continue
                }
                let new = newTarget(step.target, kind: exercise.kind, direction: direction, easy: result.feeling <= 2)
                guard new != step.target else { continue }
                plan.steps[index].target = new
                adjustments.append(Adjustment(date: result.date, exerciseID: exerciseID, planName: plan.name, from: step.target, to: new))
            }
        }
        return (plan, adjustments)
    }

    /// À partir de cette cible, on propose une variante plus dure plutôt que d'allonger la série.
    static func masteredTarget(_ kind: Exercise.Kind) -> Int { kind == .reps ? 15 : 60 }

    static func newTarget(_ target: Int, kind: Exercise.Kind, direction: Int, easy: Bool) -> Int {
        switch kind {
        case .reps: (target + direction * (easy ? 2 : 1)).clamped(min(target, 3)...max(target, 50))
        case .duration: (target + direction * (easy ? 10 : 5)).clamped(min(target, 10)...max(target, 300))
        }
    }
}
