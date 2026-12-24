import Foundation
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
private let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))

private func day(_ offset: Int, _ edit: (inout DayMetrics) -> Void = { _ in }) -> DayMetrics {
    var metrics = DayMetrics(day: calendar.day(offset, from: today))
    edit(&metrics)
    return metrics
}

/// 28 jours stables, séance un jour sur deux.
private func stableHistory() -> [DayMetrics] {
    (-30...0).map { offset in
        day(offset) {
            $0.sleepHours = 8
            $0.bedtimeMinutes = -60
            $0.hrv = 50
            $0.restingHR = 60
            $0.mood = 0.5
            $0.trainingLoad = offset % 2 == 0 ? 150 : 0
        }
    }
}

private func score(_ history: [DayMetrics], weights: ScoreWeights = .init()) -> DayScore {
    ScoreEngine.score(day: today, history: history, sleepGoal: 8, weights: weights)
}

@Test func nominal() throws {
    let result = score(stableHistory())
    #expect(result.status == .ready)
    #expect(result.subscores[.sleep] == 100)
    #expect(result.subscores[.recovery] == 75)
    #expect(result.subscores[.mind] == 75)
    #expect(result.subscores[.load] == 100)
    // 100×30 + 75×35 + 75×15 + 100×20 = 8750
    #expect(abs(try #require(result.total) - 87.5) < 0.001)
}

@Test func missingWeightsAreRedistributed() throws {
    var history = stableHistory()
    history[history.count - 1].mood = nil
    let result = score(history)
    #expect(result.missing == [.mind])
    let total = try #require(result.total)
    let expected: Double = 7625.0 / 85.0
    #expect(abs(total - expected) < 0.001)
    #expect(result.explanation.contains("sans données d'humeur"))
}

@Test func calibrationThenReady() {
    let short = Array(stableHistory().suffix(6))
    #expect(score(short).status == .calibrating)
    #expect(score(short).calibrationDays == 6)
    #expect(score(short).total == nil)
    #expect(score(Array(stableHistory().suffix(7))).status == .ready)
}

@Test func noDataAndZeroWeights() {
    #expect(score([]).status == .noData)
    var weights = ScoreWeights()
    SubscoreKind.allCases.forEach { weights[$0] = 0 }
    #expect(score(stableHistory(), weights: weights).total == nil)
}

@Test func extremesStayInRange() throws {
    for (sleep, hrv, hr, mood, load) in [(0.0, 1.0, 180.0, -1.0, 100_000.0), (24, 500, 20, 1, 0)] {
        var history = stableHistory()
        history[history.count - 1] = day(0) {
            $0.sleepHours = sleep; $0.bedtimeMinutes = 900; $0.hrv = hrv; $0.restingHR = hr; $0.mood = mood; $0.trainingLoad = load
        }
        let result = score(history)
        #expect((0...100).contains(try #require(result.total)))
        #expect(result.subscores.values.allSatisfy { (0...100).contains($0) })
    }
}

@Test func restartFromZeroDoesNotPunishFirstSessions() {
    #expect(ScoreEngine.loadScore(loads: [150] + Array(repeating: 0, count: 27)).value == nil)
    #expect(ScoreEngine.loadScore(loads: Array(repeating: 0, count: 28)).value == nil)
}

@Test func loadZones() throws {
    func week(_ load: Double) -> [Double] { [load] + Array(repeating: 0, count: 6) }
    #expect(ScoreEngine.loadScore(loads: week(100) + week(100) + week(100) + week(100)).value == 100)
    #expect(try #require(ScoreEngine.loadScore(loads: week(0) + week(100) + week(100) + week(100)).value) == 40)
    #expect(try #require(ScoreEngine.loadScore(loads: week(400) + week(100) + week(100) + week(100)).value) < 20)
}

@Test func irregularBedtimeLowersSleep() throws {
    var history = stableHistory()
    history[history.count - 1].bedtimeMinutes = 60 // coucher 2 h plus tard
    #expect(try #require(score(history).subscores[.sleep]) == 80)
}

@Test func neutralMoodIsNotCalledLow() {
    var history = stableHistory()
    history[history.count - 1].mood = 0
    #expect(!score(history).explanation.lowercased().contains("moral"))
}

@Test func snapshotRoundTrip() throws {
    let snapshot = ScoreSnapshot(score: score(stableHistory()), trend: [], isDemo: true)
    #expect(try JSONDecoder().decode(ScoreSnapshot.self, from: JSONEncoder().encode(snapshot)) == snapshot)
}

@Test func demoDataIsStableAndScorable() {
    let history = DemoData.history(now: today)
    #expect(history == DemoData.history(now: today))
    let scores = ScoreEngine.scores(history: history, sleepGoal: 8, weights: .init())
    #expect(scores.count == 60)
    #expect(scores.last?.status == .ready)
}
