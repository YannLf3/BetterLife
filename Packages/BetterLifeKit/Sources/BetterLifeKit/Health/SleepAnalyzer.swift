import Foundation

public enum SleepStage: String, Codable, CaseIterable, Sendable, Identifiable {
    case awake, rem, core, deep

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .awake: "Éveil"
        case .rem: "Paradoxal"
        case .core: "Léger"
        case .deep: "Profond"
        }
    }
}

public struct SleepSegment: Equatable, Sendable, Identifiable {
    public var stage: SleepStage
    public var interval: DateInterval
    public var id: String { "\(stage.rawValue)\(interval.start.timeIntervalSince1970)" }

    public init(stage: SleepStage, interval: DateInterval) {
        self.stage = stage
        self.interval = interval
    }
}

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

    /// Heures par phase pendant la nuit principale.
    public static func stageHours(_ segments: [SleepSegment], during night: DateInterval) -> [SleepStage: Double] {
        Dictionary(grouping: segments, by: \.stage).compactMapValues { parts in
            let hours = merge(parts.compactMap { $0.interval.intersection(with: night) }).reduce(0) { $0 + $1.duration } / 3600
            return hours > 0 ? hours : nil
        }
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
