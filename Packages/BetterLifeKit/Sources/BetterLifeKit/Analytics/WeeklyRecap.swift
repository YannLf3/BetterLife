import Foundation

/// Récapitulatif chiffré d'une semaine (lundi à dimanche), base du bilan.
public struct WeeklyRecap: Codable, Equatable, Sendable {
    public struct Figure: Codable, Equatable, Sendable {
        public var current: Double?
        public var previous: Double?

        /// Variation en %, si les deux semaines ont des données.
        public var change: Double? {
            guard let current, let previous, abs(previous) > 0.001 else { return nil }
            return (current - previous) / abs(previous) * 100
        }
    }

    public var weekStart: Date
    public var figures: [String: Figure]
    public var workoutCount: Int
    public var workoutGoal: Int
    public var bestDay: Date?
    public var bestScore: Double?
    public var worstDay: Date?
    public var worstScore: Double?

    public subscript(metric: Metric) -> Figure { figures[metric.rawValue] ?? Figure() }

    public var hasData: Bool { workoutCount > 0 || figures.values.contains { $0.current != nil } }

    public init(weekStart: Date, metrics: [DayMetrics], scores: [DayScore], workoutGoal: Int, calendar: Calendar = .betterLife) {
        let start = calendar.startOfWeek(for: weekStart)
        let scoreByDay = Dictionary(scores.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        func days(_ offset: Int) -> [DayMetrics] {
            let lower = calendar.day(offset, from: start), upper = calendar.day(offset + 7, from: start)
            return metrics.filter { $0.day >= lower && $0.day < upper }
        }
        let week = days(0), before = days(-7)

        var figures: [String: Figure] = [:]
        for metric in Metric.allCases {
            func average(_ days: [DayMetrics]) -> Double? {
                let values = days.compactMap { metric.value($0, score: scoreByDay[$0.day]) }
                // L'entraînement se lit en total de la semaine, le reste en moyenne.
                return metric == .workouts ? (values.contains { $0 > 0 } ? values.reduce(0, +) : nil) : values.mean
            }
            figures[metric.rawValue] = Figure(current: average(week), previous: average(before))
        }
        self.weekStart = start
        self.figures = figures
        self.workoutGoal = workoutGoal
        workoutCount = week.reduce(0) { $0 + $1.workoutCount }

        let scored = week.compactMap { day in scoreByDay[day.day]?.total.map { (day.day, $0) } }
        if scored.count >= 2, let best = scored.max(by: { $0.1 < $1.1 }), let worst = scored.min(by: { $0.1 < $1.1 }) {
            (bestDay, bestScore) = (best.0, best.1)
            (worstDay, worstScore) = (worst.0, worst.1)
        }
    }

    static func dayName(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).locale(.french))
    }

    /// Données transmises à l'IA locale : uniquement ce qui a été mesuré.
    public var promptText: String {
        var lines = Metric.allCases.compactMap { metric -> String? in
            // Le poids varie trop d'un jour à l'autre pour être commenté chaque semaine.
            guard metric != .weight, let value = self[metric].current else { return nil }
            var line = "- \(metric.title) (\(metric == .workouts ? "total" : "moyenne")) : \(metric.format(value))"
            if let change = self[metric].change { line += ", \(change >= 0 ? "+" : "")\(change.french()) % par rapport à la semaine d'avant" }
            return line
        }
        lines.append("- Séances faites : \(workoutCount) sur \(workoutGoal) prévues")
        if let bestDay, let bestScore, let worstDay, let worstScore {
            lines.append("- Meilleur jour : \(Self.dayName(bestDay)) (score \(bestScore.french()))")
            lines.append("- Jour le plus difficile : \(Self.dayName(worstDay)) (score \(worstScore.french()))")
        }
        return lines.joined(separator: "\n")
    }
}

/// Bilan sans IA, à partir de règles simples.
public enum RuleBasedReport {
    public static func text(for recap: WeeklyRecap) -> String {
        guard recap.hasData else { return "Pas assez de données cette semaine pour faire un bilan." }
        var sentences: [String] = []

        if let score = recap[.score].current {
            var sentence = "Ton score moyen est de \(score.french()) sur 100"
            if let change = recap[.score].change {
                sentence += abs(change) < 3 ? ", stable par rapport à la semaine d'avant"
                    : ", en \(change > 0 ? "hausse" : "baisse") de \(abs(change).french()) %"
            }
            sentences.append(sentence + ".")
        }

        switch recap.workoutCount {
        case 0: sentences.append("Aucune séance cette semaine : une courte suffit pour relancer.")
        case recap.workoutGoal...: sentences.append("Objectif sport atteint avec \(recap.workoutCount) séance\(recap.workoutCount > 1 ? "s" : ""), bravo.")
        default: sentences.append("Tu as fait \(recap.workoutCount) séance\(recap.workoutCount > 1 ? "s" : "") sur \(recap.workoutGoal).")
        }

        if let sleep = recap[.sleep].current { sentences.append("Tu as dormi \(sleep.hoursText) par nuit en moyenne.") }

        // Une baisse de FC au repos est une bonne nouvelle, d'où le signe inversé.
        let changes = [(Metric.sleep, 1.0), (.hrv, 1), (.restingHR, -1), (.mood, 1), (.water, 1), (.habits, 1)]
            .compactMap { metric, sign in recap[metric].change.map { (metric, $0, $0 * sign) } }
            .filter { abs($0.1) >= 5 }
        if let best = changes.filter({ $0.2 > 0 }).max(by: { $0.2 < $1.2 }) {
            sentences.append("Point fort : \(best.0.title) (\(signed(best.1)) %).")
        }
        if let worst = changes.filter({ $0.2 < 0 }).min(by: { $0.2 < $1.2 }) {
            sentences.append("À surveiller : \(worst.0.title) (\(signed(worst.1)) %).")
        }
        if let best = recap.bestDay, let worst = recap.worstDay, best != worst {
            sentences.append("Meilleur jour : \(WeeklyRecap.dayName(best)). Le plus difficile : \(WeeklyRecap.dayName(worst)).")
        }
        return sentences.joined(separator: " ")
    }

    private static func signed(_ value: Double) -> String { "\(value > 0 ? "+" : "")\(value.french())" }
}
