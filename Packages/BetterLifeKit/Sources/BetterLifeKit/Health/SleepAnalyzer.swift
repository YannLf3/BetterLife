import Foundation

/// Regroupe des intervalles de sommeil bruts (iPhone + montre) en une nuit.
public enum SleepAnalyzer {
    public struct Night: Equatable, Sendable {
        public var hours: Double
        /// Bloc de sommeil principal (sans les siestes).
        public var main: DateInterval
    }

    /// Fusionne les intervalles qui se chevauchent pour ne pas compter deux fois la même heure.
    public static func merge(_ intervals: [DateInterval], maxGap: TimeInterval = 0) -> [DateInterval] {
        var result: [DateInterval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, interval.start.timeIntervalSince(last.end) <= maxGap {
                result[result.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                result.append(interval)
            }
        }
        return result
    }

    /// Une nuit va de 18 h la veille à 18 h, et compte pour le jour du réveil.
    public static func nights(_ intervals: [DateInterval], calendar: Calendar = .betterLife) -> [Date: Night] {
        let groups = Dictionary(grouping: merge(intervals)) { interval in
            let hour = calendar.component(.hour, from: interval.start)
            return calendar.day(hour >= 18 ? 1 : 0, from: interval.start)
        }
        return groups.compactMapValues { parts in
            // Un réveil de moins de 90 min ne coupe pas la nuit en deux.
            guard let main = merge(parts, maxGap: 90 * 60).max(by: { $0.duration < $1.duration }) else { return nil }
            return Night(hours: parts.reduce(0) { $0 + $1.duration } / 3600, main: main)
        }
    }
}
