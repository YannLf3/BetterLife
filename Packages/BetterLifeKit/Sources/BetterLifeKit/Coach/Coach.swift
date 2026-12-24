import Foundation

/// Conseil du jour, par règles simples. Bien-être uniquement, jamais d'avis médical.
public struct CoachAdvice: Equatable, Sendable {
    public enum Kind: String, Sendable { case go, light, rest, done }
    public var kind: Kind
    public var title: String
    public var text: String
    /// Séance proposée, déjà allégée si besoin.
    public var plan: WorkoutPlan?
}

public enum Coach {
    public static func advice(score: DayScore?, today: PlannedDay?, lightPlan: WorkoutPlan?) -> CoachAdvice {
        if today?.isDone == true {
            return CoachAdvice(kind: .done, title: "Séance faite, bravo", text: "Bois un verre d'eau et couche-toi à l'heure : c'est là que tu progresses.")
        }
        let planned = today?.plan
        guard let score, let total = score.total else {
            // Pas encore de base personnelle : on ne prétend pas savoir.
            return CoachAdvice(kind: planned == nil ? .rest : .light, title: planned.map { "Au programme : \($0.name)" } ?? "Rien de prévu aujourd'hui",
                               text: "Ton score se calibre encore. Fie-toi à tes sensations et garde de la marge.", plan: planned)
        }
        let recovery = score.subscores[.recovery] ?? total
        if total < 45 || recovery < 35 {
            return CoachAdvice(kind: .rest, title: "Journée à ménager",
                               text: planned == nil ? "Une marche tranquille ou quelques minutes de respiration suffisent." : "Ta séance peut attendre demain. Marche ou respiration si tu en as envie.")
        }
        if total < 70 || recovery < 50 {
            guard let planned else {
                return CoachAdvice(kind: .light, title: "Bouge en douceur", text: "Rien de prévu : une marche ou une séance courte, si tu te sens bien.", plan: lightPlan)
            }
            var plan = planned
            plan.rounds = max(1, planned.rounds - 1)
            return CoachAdvice(kind: .light, title: "Séance allégée",
                               text: plan.rounds < planned.rounds ? "\(planned.name), avec un tour de moins : forme moyenne aujourd'hui." : "\(planned.name), à ton rythme : forme moyenne aujourd'hui.", plan: plan)
        }
        if let planned {
            return CoachAdvice(kind: .go, title: "C'est le bon jour", text: "\(planned.name) est prévu et tu es en forme.", plan: planned)
        }
        return CoachAdvice(kind: .go, title: "En forme, jour de repos", text: "Profites-en, ou avance une séance si l'envie est là.", plan: lightPlan)
    }
}
