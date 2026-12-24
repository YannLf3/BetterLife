import Foundation

public struct BadgeStats: Equatable, Sendable {
    public var workoutDates: [Date] = []
    public var waterGoalDays: [Date] = []
    /// Jours où toutes les habitudes actives ont été tenues.
    public var perfectHabitDays: [Date] = []
    public var habitsCompleted = 0

    public init() {}
}

public struct BadgeDefinition: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    public var symbol: String
}

public enum BadgeEngine {
    public static let all: [BadgeDefinition] = [
        BadgeDefinition(id: "first-workout", title: "Première séance", detail: "Faire une séance", symbol: "figure.run"),
        BadgeDefinition(id: "workouts-10", title: "10 séances", detail: "Faire 10 séances", symbol: "10.circle.fill"),
        BadgeDefinition(id: "workouts-50", title: "50 séances", detail: "Faire 50 séances", symbol: "50.circle.fill"),
        BadgeDefinition(id: "workouts-100", title: "100 séances", detail: "Faire 100 séances", symbol: "trophy.fill"),
        BadgeDefinition(id: "streak-4-weeks", title: "Un mois régulier", detail: "4 semaines d'affilée à 2 séances ou plus", symbol: "calendar"),
        BadgeDefinition(id: "water-7", title: "Bien hydraté", detail: "Objectif d'eau tenu 7 jours d'affilée", symbol: "drop.fill"),
        BadgeDefinition(id: "habits-7", title: "Semaine parfaite", detail: "Toutes les habitudes tenues 7 jours d'affilée", symbol: "checkmark.seal.fill")
    ]

    public static func earned(_ stats: BadgeStats, calendar: Calendar = .betterLife) -> Set<String> {
        var result: Set<String> = []
        let count = stats.workoutDates.count
        for (threshold, id) in [(1, "first-workout"), (10, "workouts-10"), (50, "workouts-50"), (100, "workouts-100")] where count >= threshold {
            result.insert(id)
        }
        let weeks = Dictionary(grouping: stats.workoutDates) { calendar.startOfWeek(for: $0) }.filter { $0.value.count >= 2 }.keys
        if longestStreak(Array(weeks), step: 7, calendar: calendar) >= 4 { result.insert("streak-4-weeks") }
        if longestStreak(stats.waterGoalDays, step: 1, calendar: calendar) >= 7 { result.insert("water-7") }
        if longestStreak(stats.perfectHabitDays, step: 1, calendar: calendar) >= 7 { result.insert("habits-7") }
        return result
    }

    static func longestStreak(_ dates: [Date], step: Int, calendar: Calendar) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) }).sorted()
        var best = 0
        var current = 0
        var previous: Date?
        for day in days {
            current = previous.map { calendar.daysBetween($0, day) == step } == true ? current + 1 : 1
            best = max(best, current)
            previous = day
        }
        return best
    }

    // MARK: Niveaux

    public static func xp(_ stats: BadgeStats) -> Int {
        stats.workoutDates.count * 50 + stats.waterGoalDays.count * 10 + stats.habitsCompleted * 10
    }

    /// Le niveau n demande 100 XP de plus que le précédent : 100, 300, 600, 1000…
    public static func level(xp: Int) -> (level: Int, progress: Double, next: Int) {
        var level = 1
        var floor = 0
        while xp >= floor + level * 100 {
            floor += level * 100
            level += 1
        }
        return (level, Double(xp - floor) / Double(level * 100), floor + level * 100)
    }
}
