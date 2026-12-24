import Foundation

/// Une conclusion personnelle : deux groupes de jours comparés, avec une différence nette.
public struct Insight: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var outcome: Metric
    /// Moyenne les jours concernés, puis les autres jours.
    public var with: Double
    public var without: Double
    public var daysWith: Int
    public var daysWithout: Int
    public var condition: String
    /// Force statistique (t de Welch), pour trier.
    public var strength: Double

    /// `nil` : ni bon ni mauvais en soi.
    public var isGood: Bool { outcome == .restingHR ? with < without : with > without }
}

public enum InsightEngine {
    static let window = 180
    static let minimumPerGroup = 12
    /// Une douzaine de comparaisons sont testées à la fois : seuil plus strict que le classique 2.
    static let minimumStrength = 3.0

    private enum Driver {
        case sleep, workout, mindful, water, habits, bedtime

        func value(_ day: DayMetrics) -> Double? {
            switch self {
            case .sleep: day.sleepHours
            case .workout: Double(min(1, day.workoutCount))
            case .mindful: (day.mindfulMinutes ?? 0) > 0 ? 1 : 0
            case .water: day.waterLiters
            case .habits: day.habitCompletion.map { $0 >= 1 ? 1 : 0 }
            case .bedtime: day.bedtimeMinutes
            }
        }

        var isYesNo: Bool { [.workout, .mindful, .habits].contains(self) }

        /// Seuil lisible, près de la médiane.
        func threshold(_ values: [Double]) -> Double {
            guard !isYesNo else { return 0.5 }
            let median = values.sorted()[values.count / 2]
            let step = self == .bedtime ? 15.0 : 0.25
            return (median / step).rounded() * step
        }

        func condition(_ threshold: Double) -> String {
            switch self {
            case .sleep: "tu dors plus de \(threshold.hoursText)"
            case .workout: "tu fais du sport"
            case .mindful: "tu respires ou médites"
            case .water: "tu bois plus de \(threshold.french(2)) L"
            case .habits: "tu tiens toutes tes habitudes"
            case .bedtime:
                "tu te couches après \(((Int(threshold) + 1440) % 1440) / 60) h \(String(format: "%02d", ((Int(threshold) + 1440) % 1440) % 60))"
            }
        }
    }

    /// `lag` 1 : effet mesuré le lendemain (la nuit appartient au jour du réveil).
    private static let pairs: [(Driver, Metric, Int)] = [
        (.sleep, .mood, 0), (.sleep, .hrv, 0), (.sleep, .restingHR, 0),
        (.bedtime, .sleep, 0), (.bedtime, .hrv, 0),
        (.workout, .mood, 0), (.workout, .sleep, 1), (.workout, .hrv, 1),
        (.mindful, .mood, 0), (.mindful, .sleep, 1),
        (.water, .mood, 0), (.habits, .mood, 0)
    ]

    public static func insights(_ history: [DayMetrics], calendar: Calendar = .betterLife) -> [Insight] {
        let days = Array(history.sorted { $0.day < $1.day }.suffix(window))
        let byDay = Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        return pairs.compactMap { driver, outcome, lag -> Insight? in
            let samples = days.compactMap { day -> (Double, Double)? in
                guard let cause = driver.value(day), let target = lag == 0 ? day : byDay[calendar.day(lag, from: day.day)],
                      let effect = outcome.value(target, score: nil) else { return nil }
                return (cause, effect)
            }
            guard samples.count >= minimumPerGroup * 2 else { return nil }
            let threshold = driver.threshold(samples.map(\.0))
            let with = samples.filter { $0.0 > threshold }.map(\.1), without = samples.filter { $0.0 <= threshold }.map(\.1)
            guard with.count >= minimumPerGroup, without.count >= minimumPerGroup, let a = with.mean, let b = without.mean,
                  let sa = with.standardDeviation, let sb = without.standardDeviation else { return nil }
            let error = (sa * sa / Double(with.count) + sb * sb / Double(without.count)).squareRoot()
            guard error > 1e-9 else { return nil }
            let strength = abs(a - b) / error
            guard strength >= minimumStrength, let difference = describe(a - b, outcome, lag: lag) else { return nil }
            let condition = driver.condition(threshold)
            return Insight(id: "\(driver)-\(outcome.rawValue)", title: "Les jours où \(condition), \(difference).", outcome: outcome,
                           with: a, without: b, daysWith: with.count, daysWithout: without.count, condition: condition, strength: strength)
        }
        .sorted { $0.strength > $1.strength }
    }

    /// `nil` si l'écart est trop petit pour compter dans la vraie vie.
    private static func describe(_ gap: Double, _ outcome: Metric, lag: Int) -> String? {
        let size = abs(gap)
        switch outcome {
        case .mood: return size < 3 ? nil : "ton humeur est plus \(gap > 0 ? "haute" : "basse") de \(size.french()) points sur 100"
        case .hrv: return size < 2 ? nil : "ta VFC est plus \(gap > 0 ? "haute" : "basse") de \(size.french()) ms\(lag == 1 ? " la nuit suivante" : "")"
        case .restingHR: return size < 1 ? nil : "ton cœur au repos bat \(size.french(1)) fois de \(gap > 0 ? "plus" : "moins") par minute"
        case .sleep:
            let minutes = (size * 60).rounded()
            return minutes < 10 ? nil : "tu dors \(minutes.french()) min de \(gap > 0 ? "plus" : "moins")\(lag == 1 ? " la nuit suivante" : "")"
        default: return nil
        }
    }
}
