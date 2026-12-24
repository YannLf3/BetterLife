import Foundation
import SwiftData
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
private let monday = calendar.startOfWeek(for: Date(timeIntervalSince1970: 1_800_000_000))

@Test func pearson() throws {
    let up = (0..<14).map { (x: Double($0), y: Double($0) * 2 + 1) }
    #expect(abs(try #require(Correlation(up)).coefficient - 1) < 1e-9)
    #expect(abs(try #require(Correlation(up.map { ($0.x, -$0.y) })).coefficient + 1) < 1e-9)
    #expect(Correlation(Array(up.prefix(13))) == nil)
    #expect(Correlation(up.map { ($0.x, 5) }) == nil)
    #expect(Correlation(up)?.sentence == "Corrélation très forte positive")
}

private func week(_ offset: Int, sleep: Double, workouts: Int) -> [DayMetrics] {
    (0..<7).map { index in
        var metrics = DayMetrics(day: calendar.day(offset * 7 + index, from: monday))
        metrics.sleepHours = sleep
        if index < workouts { metrics.workoutCount = 1; metrics.workoutMinutes = 30 }
        return metrics
    }
}

@Test func recapComparesWeeks() throws {
    let recap = WeeklyRecap(weekStart: monday, metrics: week(-1, sleep: 6, workouts: 1) + week(0, sleep: 7.5, workouts: 3) + week(1, sleep: 1, workouts: 7),
                            scores: [], workoutGoal: 3)
    #expect(recap.workoutCount == 3)
    #expect(recap[.sleep].current == 7.5)
    #expect(try #require(recap[.sleep].change) == 25)
    #expect(recap[.workouts].current == 90)
    let text = RuleBasedReport.text(for: recap)
    #expect(text.contains("Objectif sport atteint avec 3 séances"))
    #expect(text.contains("Point fort : Sommeil (+25 %)"))
}

@Test func emptyWeekSaysSo() {
    let recap = WeeklyRecap(weekStart: monday, metrics: [], scores: [], workoutGoal: 3)
    #expect(!recap.hasData)
    #expect(RuleBasedReport.text(for: recap).contains("Pas assez de données"))
}

@Test func csvLeavesMissingValuesEmpty() {
    var metrics = DayMetrics(day: monday)
    metrics.sleepHours = 7.5
    let lines = CSVExporter.csv(metrics: [metrics], scores: []).split(separator: "\n")
    #expect(lines.count == 2)
    #expect(lines[1].contains(";;7,50;;"))
}

@Test func backupRestoresAndMerges() throws {
    let source = ModelContext(try Database.container(inMemory: true))
    source.insert(Habit(name: "Lecture", symbol: "book.fill", isBoolean: false, goal: 20, unit: "min"))
    source.insert(JournalEntry(date: monday, text: "Bonne journée"))
    source.insert(WorkoutTemplate(DefaultPlans.all[0], order: 0))
    source.insert(HabitLog(habitID: UUID(), day: monday, value: 3))
    try source.save()
    let data = try Backup(context: source, settings: AppSettings(), metrics: []).encoded()

    let target = ModelContext(try Database.container(inMemory: true))
    let backup = try Backup.decode(data)
    try backup.restore(into: target)
    try backup.restore(into: target) // deux imports ne créent pas de doublon
    #expect(try target.fetch(FetchDescriptor<Habit>()).map(\.name) == ["Lecture"])
    #expect(try target.fetch(FetchDescriptor<JournalEntry>()).map(\.text) == ["Bonne journée"])
    #expect(try target.fetch(FetchDescriptor<WorkoutTemplate>()).map(\.plan) == [DefaultPlans.all[0]])
    #expect(try target.fetch(FetchDescriptor<HabitLog>()).count == 1)
}
