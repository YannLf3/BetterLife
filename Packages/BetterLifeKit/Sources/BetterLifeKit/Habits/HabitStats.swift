import Foundation

public enum HabitStats {
    /// Série en cours. Aujourd'hui pas encore fait ne casse pas la série.
    public static func currentStreak(_ days: [Date], today: Date = .now, calendar: Calendar = .betterLife) -> Int {
        let done = Set(days.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: today)
        if !done.contains(day) { day = calendar.day(-1, from: day) }
        var count = 0
        while done.contains(day) {
            count += 1
            day = calendar.day(-1, from: day)
        }
        return count
    }

    public static func bestStreak(_ days: [Date], calendar: Calendar = .betterLife) -> Int {
        BadgeEngine.longestStreak(days, step: 1, calendar: calendar)
    }
}
