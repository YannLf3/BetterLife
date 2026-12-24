import Foundation

/// Photo de la séance à chaque étape : si l'app est fermée, rien n'est perdu.
struct WorkoutCheckpoint: Codable, Equatable {
    var resultID: UUID
    var plan: WorkoutPlan
    var index: Int
    var results: [StepResult]
    var startDate: Date
    var pausedTotal: TimeInterval
    var updatedAt: Date
    var isVoiceEnabled: Bool
    var isDemo: Bool
    /// Séance finie, résumé pas encore enregistré.
    var isSummary = false
    var duration: TimeInterval = 0
    var workoutID: UUID?

    enum Recovery: Equatable { case summary, resume, close }

    /// Reprendre une séance coupée il y a peu, sinon la clore avec ce qui a été fait.
    func recovery(now: Date) -> Recovery {
        isSummary ? .summary : now.timeIntervalSince(updatedAt) < 30 * 60 ? .resume : .close
    }

    /// Temps d'effort jusqu'à la dernière étape connue.
    var elapsed: TimeInterval { max(0, updatedAt.timeIntervalSince(startDate) - pausedTotal) }
}
