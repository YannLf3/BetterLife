import Foundation

/// Toutes les mesures d'une journée. `nil` = pas de donnée (jamais remplacé par zéro).
public struct DayMetrics: Codable, Equatable, Sendable, Identifiable {
    public var day: Date
    public var sleepHours: Double?
    /// Minutes par rapport à minuit du jour de réveil (négatif = avant minuit).
    public var bedtimeMinutes: Double?
    public var wakeMinutes: Double?
    public var hrv: Double?
    public var restingHR: Double?
    /// Valence de -1 à 1.
    public var mood: Double?
    public var workoutCount = 0
    public var workoutMinutes = 0.0
    /// Durée (min) × effort (1 à 10).
    public var trainingLoad = 0.0
    public var activeEnergy: Double?
    public var exerciseMinutes: Double?
    public var waterLiters: Double?
    public var mindfulMinutes: Double?
    /// Part des habitudes actives tenues, de 0 à 1.
    public var habitCompletion: Double?

    /// Phases de sommeil en heures, mesurées par la montre.
    public var deepHours: Double?
    public var remHours: Double?
    public var coreHours: Double?
    public var awakeHours: Double?
    /// Émotions et causes notées ce jour-là, en français.
    public var moodLabels: [String]?
    public var moodCauses: [String]?

    /// Endurance (ml/kg/min), mesurée par la montre pendant une marche ou une course dehors.
    public var vo2Max: Double?
    public var weightKg: Double?
    public var steps: Double?

    public var id: Date { day }

    public init(day: Date) { self.day = day }

    public var hasBodyData: Bool { sleepHours != nil || hrv != nil || restingHR != nil }
}
