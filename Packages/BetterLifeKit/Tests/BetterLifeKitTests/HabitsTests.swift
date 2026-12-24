import Foundation
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
private let monday = calendar.startOfWeek(for: Date(timeIntervalSince1970: 1_800_000_000))

@Test func waterRemindersStopWhenGoalReached() {
    var settings = ReminderSettings()
    settings.waterEnabled = true
    let noon = monday.addingTimeInterval(12 * 3600)
    let open = ReminderPlanner.waterDates(settings: settings, goalReachedToday: false, now: noon)
    #expect(open.first == monday.addingTimeInterval(13 * 3600))
    #expect(open.count <= 40)
    let reached = ReminderPlanner.waterDates(settings: settings, goalReachedToday: true, now: noon)
    #expect(reached.allSatisfy { $0 >= calendar.day(1, from: monday) })
    settings.waterEnabled = false
    #expect(ReminderPlanner.waterDates(settings: settings, goalReachedToday: false, now: noon).isEmpty)
}

@Test func badges() {
    var stats = BadgeStats()
    #expect(BadgeEngine.earned(stats).isEmpty)
    stats.workoutDates = (0..<4).flatMap { [calendar.day($0 * 7, from: monday), calendar.day($0 * 7 + 2, from: monday)] }
    stats.waterGoalDays = (0..<7).map { calendar.day($0, from: monday) }
    #expect(BadgeEngine.earned(stats) == ["first-workout", "streak-4-weeks", "water-7"])
    stats.waterGoalDays.remove(at: 3)
    #expect(!BadgeEngine.earned(stats).contains("water-7"))
}

@Test func levels() {
    #expect(BadgeEngine.level(xp: 0).level == 1)
    #expect(BadgeEngine.level(xp: 100).level == 2)
    #expect(BadgeEngine.level(xp: 299).level == 2)
    #expect(BadgeEngine.level(xp: 300).level == 3)
}

@Test func watchPayloadResetsOnNewDay() {
    var payload = WatchPayload.initial
    payload.day = monday
    payload.habits = [.init(id: UUID(), name: "Lecture", symbol: "book", isBoolean: true, goal: 1, unit: "", value: 1)]
    payload.resetIfNewDay(now: monday.addingTimeInterval(3600))
    #expect(payload.habits[0].value == 1)
    payload.resetIfNewDay(now: calendar.day(1, from: monday))
    #expect(payload.habits[0].value == 0)
}
