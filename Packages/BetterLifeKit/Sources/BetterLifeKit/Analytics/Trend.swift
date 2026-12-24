import Foundation

public struct TrendPoint: Identifiable, Equatable, Sendable {
    public var day: Date
    public var value: Double
    public var id: Date { day }
    public init(day: Date, value: Double) { self.day = day; self.value = value }
}

public enum Trend {
    /// Moyenne par semaine (lundi) : une année de points quotidiens serait illisible.
    public static func weekly(_ points: [TrendPoint], calendar: Calendar = .betterLife) -> [TrendPoint] {
        Dictionary(grouping: points) { calendar.startOfWeek(for: $0.day) }
            .map { TrendPoint(day: $0.key, value: $0.value.map(\.value).mean ?? 0) }
            .sorted { $0.day < $1.day }
    }

    /// Variation en % entre la première et la seconde moitié de la période.
    public static func change(_ points: [TrendPoint]) -> Double? {
        guard points.count >= 4 else { return nil }
        let sorted = points.sorted { $0.day < $1.day }.map(\.value), half = sorted.count / 2
        guard let before = sorted.prefix(half).mean, let after = sorted.suffix(half).mean, abs(before) > 0.001 else { return nil }
        return (after - before) / abs(before) * 100
    }
}
