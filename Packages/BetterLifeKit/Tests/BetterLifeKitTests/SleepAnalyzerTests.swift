import Foundation
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
private let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
private func interval(_ from: Double, _ to: Double) -> DateInterval {
    DateInterval(start: day.addingTimeInterval(from * 3600), end: day.addingTimeInterval(to * 3600))
}

@Test func overlappingSourcesCountOnce() throws {
    let nights = SleepAnalyzer.nights([interval(-1, 6), interval(-0.5, 6.5)])
    #expect(try #require(nights[day]).hours == 7.5)
}

@Test func shortWakeKeepsOneNightAndNapIsSeparate() throws {
    let night = try #require(SleepAnalyzer.nights([interval(-1, 3), interval(3.5, 7), interval(14, 15)])[day])
    #expect(night.hours == 8.5)
    #expect(night.main == interval(-1, 7))
}

@Test func sleepAfterMidnightBelongsToSameDay() {
    #expect(Array(SleepAnalyzer.nights([interval(1, 8)]).keys) == [day])
}
