import Foundation

/// État complet envoyé par l'iPhone à la montre (seul le plus récent compte).
public struct WatchPayload: Codable, Sendable {
    public struct HabitItem: Codable, Sendable, Identifiable, Equatable {
        public var id: UUID
        public var name: String
        public var symbol: String
        public var isBoolean: Bool
        public var goal: Double
        public var unit: String
        public var value: Double

        public init(id: UUID, name: String, symbol: String, isBoolean: Bool, goal: Double, unit: String, value: Double) {
            self.id = id
            self.name = name
            self.symbol = symbol
            self.isBoolean = isBoolean
            self.goal = goal
            self.unit = unit
            self.value = value
        }

        public var isDone: Bool { value >= goal }
    }

    public var day: Date
    public var snapshot: ScoreSnapshot?
    public var templates: [WorkoutPlan]
    public var habits: [HabitItem]
    public var waterGoalLiters: Double
    public var voiceEnabled: Bool
    public var isDemo: Bool
    /// Séance prévue ou conseillée aujourd'hui, et conseil du coach.
    public var suggestedPlan: WorkoutPlan?
    public var coachTitle: String?
    /// Forme ressentie déjà notée aujourd'hui (1 à 5).
    public var checkIn: Int?

    public init(day: Date, snapshot: ScoreSnapshot?, templates: [WorkoutPlan], habits: [HabitItem],
                waterGoalLiters: Double, voiceEnabled: Bool, isDemo: Bool) {
        self.day = day
        self.snapshot = snapshot
        self.templates = templates
        self.habits = habits
        self.waterGoalLiters = waterGoalLiters
        self.voiceEnabled = voiceEnabled
        self.isDemo = isDemo
    }

    /// Utilisé tant que l'iPhone n'a rien envoyé : les séances par défaut restent faisables.
    public static var initial: WatchPayload {
        WatchPayload(day: Calendar.betterLife.startOfDay(for: .now), snapshot: nil, templates: DefaultPlans.all,
                     habits: [], waterGoalLiters: 2, voiceEnabled: true, isDemo: false)
    }

    /// Les valeurs du jour repartent de zéro quand la date a changé.
    public mutating func resetIfNewDay(now: Date = .now) {
        let today = Calendar.betterLife.startOfDay(for: now)
        guard day != today else { return }
        day = today
        for index in habits.indices { habits[index].value = 0 }
        suggestedPlan = nil
        coachTitle = nil
        checkIn = nil
    }
}

/// Événement envoyé par la montre à l'iPhone (file d'attente garantie par WatchConnectivity).
public enum WatchEvent: Codable, Sendable {
    case workout(WorkoutResult)
    /// Valeur absolue du jour : recevoir deux fois l'événement ne change rien.
    case habit(id: UUID, day: Date, value: Double)
    case journal(id: UUID, date: Date, text: String)
    case checkIn(day: Date, value: Int)
}
