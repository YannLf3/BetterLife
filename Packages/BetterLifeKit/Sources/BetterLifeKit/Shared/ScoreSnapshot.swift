import Foundation

/// Photo du score, lue par les widgets et la complication (aucune requête HealthKit de leur côté).
public struct ScoreSnapshot: Codable, Equatable, Sendable {
    public struct TrendPoint: Codable, Equatable, Sendable, Identifiable {
        public var day: Date
        public var total: Double?
        public var id: Date { day }
        public init(day: Date, total: Double?) {
            self.day = day
            self.total = total
        }
    }

    public var score: DayScore
    public var trend: [TrendPoint]
    public var isDemo: Bool
    public var updatedAt: Date

    public init(score: DayScore, trend: [TrendPoint], isDemo: Bool, updatedAt: Date = .now) {
        self.score = score
        self.trend = trend
        self.isDemo = isDemo
        self.updatedAt = updatedAt
    }

    /// Exemple affiché dans la galerie de widgets.
    public static var placeholder: ScoreSnapshot {
        let calendar = Calendar.betterLife
        let values: [Double] = [62, 70, 66, 74, 71, 79, 78]
        var score = DayScore(day: calendar.startOfDay(for: .now))
        score.status = .ready
        score.total = 78
        score.subscores = [.sleep: 82, .recovery: 76, .mind: 70, .load: 85]
        score.explanation = "Bonne forme aujourd'hui."
        return ScoreSnapshot(
            score: score,
            trend: values.enumerated().map { TrendPoint(day: calendar.day($0.offset - 6, from: .now), total: $0.element) },
            isDemo: false)
    }
}
