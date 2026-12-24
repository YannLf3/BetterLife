import Foundation
import SwiftData
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
private let monday = calendar.startOfWeek(for: Date(timeIntervalSince1970: 1_800_000_000))

/// Hasard reproductible.
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 29)
    }
}

private func scores(_ count: Int, seed: UInt64 = 7) -> [DayScore] {
    var dice = Dice(state: seed)
    return (0..<count).map { index in
        var score = DayScore(day: calendar.day(index, from: monday))
        for kind in SubscoreKind.allCases { score.subscores[kind] = Double.random(in: 20...100, using: &dice) }
        score.total = SubscoreKind.allCases.reduce(0) { $0 + score.subscores[$1]! * ScoreWeights()[$1] } / 100
        return score
    }
}

@Test func tunerWaitsForEnoughDays() {
    let list = scores(20)
    #expect(ScoreTuner.evaluate(scores: list, checkIns: Dictionary(uniqueKeysWithValues: list.map { ($0.day, 3) }), weights: ScoreWeights()) == .needsMoreDays(20))
    let more = scores(40)
    #expect(ScoreTuner.evaluate(scores: more, checkIns: Dictionary(uniqueKeysWithValues: more.map { ($0.day, 3) }), weights: ScoreWeights()) == .noVariation)
}

@Test func tunerFindsWhatMatters() {
    let list = scores(60)
    // Ressenti fait uniquement d'humeur : son poids doit monter.
    let answers = Dictionary(uniqueKeysWithValues: list.map { ($0.day, Int(($0.subscores[.mind]! / 20).rounded()).clamped(1...5)) })
    guard case let .suggest(weights, match, newMatch) = ScoreTuner.evaluate(scores: list, checkIns: answers, weights: ScoreWeights()) else {
        Issue.record("suggestion attendue"); return
    }
    #expect(weights.mind > 40)
    #expect(newMatch > match)
}

@Test func tunerRarelySuggestsOnRandomAnswers() {
    var suggestions = 0
    for seed in 1...20 {
        var dice = Dice(state: UInt64(seed) &* 977)
        let list = scores(40, seed: UInt64(seed) &* 31)
        let answers = Dictionary(uniqueKeysWithValues: list.map { ($0.day, Int.random(in: 1...5, using: &dice)) })
        if case .suggest = ScoreTuner.evaluate(scores: list, checkIns: answers, weights: ScoreWeights()) { suggestions += 1 }
    }
    #expect(suggestions <= 3)
}

@Test func insightsNeedARealEffect() {
    var dice = Dice(state: 5)
    func history(effect: Double) -> [DayMetrics] {
        (0..<90).map { index in
            var day = DayMetrics(day: calendar.day(index, from: monday))
            day.workoutCount = index % 2
            day.mood = 0.1 + (index % 2 == 1 ? effect : 0) + Double.random(in: -0.2...0.2, using: &dice)
            return day
        }
    }
    let found = InsightEngine.insights(history(effect: 0.3))
    #expect(found.first?.id == "workout-mood")
    #expect(found.first?.title.contains("plus haute") == true)
    #expect(InsightEngine.insights(history(effect: 0)).isEmpty)
    #expect(InsightEngine.insights(Array(history(effect: 0.3).prefix(20))).isEmpty)
}

@Test func everyGoalHasEightWeeksWithKnownPlans() {
    for goal in TrainingGoal.allCases {
        let weeks = TrainingProgram.weeks(goal)
        #expect(weeks.map(\.number) == Array(1...8))
        #expect(weeks.flatMap(\.sessions).allSatisfy { $0.plan != nil })
        #expect(TrainingProgram.plans(goal).allSatisfy { !$0.phases.isEmpty })
    }
    #expect(Set(DefaultPlans.library.map(\.id)).count == DefaultPlans.library.count)
}

@Test func plannerUsesChosenGoal() {
    var settings = AppSettings()
    settings.programStart = monday
    settings.programGoal = .strength
    let week = WeekPlanner.week(of: monday, settings: settings, plans: DefaultPlans.all, workoutDates: [])
    #expect(week.compactMap(\.plan).first?.name == "Force du bas du corps")
}

@Test func reviewComparesStartAndEnd() throws {
    let run = ProgramRun(goal: .restart, start: monday)
    let metrics = (-14..<56).map { index in
        var day = DayMetrics(day: calendar.day(index, from: monday))
        day.restingHR = index < 28 ? 64 : 58
        return day
    }
    func result(_ day: Int, _ done: Int) -> WorkoutResult {
        WorkoutResult(date: calendar.day(day, from: monday), planID: UUID(), planName: "T", durationSeconds: 1,
                      steps: [StepResult(stepID: UUID(), exerciseID: "squat", round: 1, target: 10, done: done)], feeling: 3, healthKitID: nil)
    }
    let results = [result(1, 10), result(40, 16)]
    let review = try #require(ProgramReview(run: run, metrics: metrics, results: results, workoutDates: results.map(\.date), now: calendar.day(100, from: monday)))
    #expect(review.rows.map(\.before) == [64])
    #expect(review.rows.map(\.after) == [58])
    #expect(review.exercises.first?.after == 16)
    #expect(review.sessionsDone == 2)
    #expect(ProgramReview(run: run, metrics: metrics, results: [], workoutDates: [], now: calendar.day(10, from: monday)) == nil)
}

@Test func checkpointDecidesHowToRecover() throws {
    var checkpoint = WorkoutCheckpoint(resultID: UUID(), plan: DefaultPlans.all[0], index: 5, results: [], startDate: monday, pausedTotal: 60,
                                       updatedAt: monday.addingTimeInterval(600), isVoiceEnabled: true, isDemo: false)
    #expect(checkpoint.elapsed == 540)
    #expect(checkpoint.recovery(now: monday.addingTimeInterval(700)) == .resume)
    #expect(checkpoint.recovery(now: monday.addingTimeInterval(10_000)) == .close)
    checkpoint.isSummary = true
    #expect(checkpoint.recovery(now: monday.addingTimeInterval(1_000_000)) == .summary)
    #expect(try JSONDecoder().decode(WorkoutCheckpoint.self, from: JSONEncoder().encode(checkpoint)) == checkpoint)
}

@Test func autoBackupKeepsOnlyRecentOwnFiles() throws {
    #expect(AutoBackup.isDue(last: nil))
    #expect(!AutoBackup.isDue(last: monday, now: calendar.day(6, from: monday)))
    #expect(AutoBackup.isDue(last: monday, now: calendar.day(7, from: monday)))
    let ours = (0..<10).map { AutoBackup.fileName(calendar.day($0, from: monday)) }
    #expect(AutoBackup.outdated(ours + ["photo.jpg", "BetterLife-auto-notes.json", "BetterLife-2026-01-01.json"]) == Array(ours.prefix(2)))
}

@Test @MainActor func autoBackupHoldsNoHealthDataAndRestores() throws {
    let context = ModelContext(try Database.container(inMemory: true))
    context.insert(JournalEntry(text: "note"))
    context.insert(CheckIn(day: monday, value: 4))
    context.insert(DailyScore(scores(1)[0]))
    try context.save()
    var day = DayMetrics(day: monday)
    day.hrv = 50
    let data = try Backup(context: context, settings: AppSettings(), metrics: [day]).withoutHealthData().encoded()

    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try AutoBackup.write(data, to: folder)
    let file = try #require(try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
    let backup = try Backup.decode(Data(contentsOf: file))
    #expect(backup.metrics.isEmpty && backup.scores.isEmpty && backup.reports.isEmpty)
    let other = ModelContext(try Database.container(inMemory: true))
    try backup.restore(into: other)
    #expect(try other.fetch(FetchDescriptor<JournalEntry>()).map(\.text) == ["note"])
    #expect(try other.fetch(FetchDescriptor<CheckIn>()).map(\.value) == [4])
}

@Test func demoShowsASuggestion() {
    for offset in 0..<7 {
        let history = DemoData.history(days: 120, now: calendar.day(offset, from: monday))
        let scores = ScoreEngine.scores(history: history, sleepGoal: 8, weights: ScoreWeights())
        guard case .suggest = ScoreTuner.evaluate(scores: scores, checkIns: DemoData.checkIns(for: scores), weights: ScoreWeights()) else {
            Issue.record("pas de proposition au jour \(offset)"); continue
        }
    }
}
