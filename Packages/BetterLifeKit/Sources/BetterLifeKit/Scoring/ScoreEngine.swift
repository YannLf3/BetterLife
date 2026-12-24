import Foundation

/// Calcul du score de forme. Fonctions pures : mêmes entrées, même résultat.
public enum ScoreEngine {
    public static let calibrationTarget = 7

    /// Scores de chaque jour de `history` (triée ou non).
    public static func scores(history: [DayMetrics], sleepGoal: Double, weights: ScoreWeights,
                              calendar: Calendar = .betterLife) -> [DayScore] {
        let byDay = Dictionary(history.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        return byDay.keys.sorted().map { score(day: $0, byDay: byDay, sleepGoal: sleepGoal, weights: weights, calendar: calendar) }
    }

    public static func score(day: Date, history: [DayMetrics], sleepGoal: Double, weights: ScoreWeights,
                             calendar: Calendar = .betterLife) -> DayScore {
        score(day: day, byDay: Dictionary(history.map { ($0.day, $0) }, uniquingKeysWith: { $1 }),
              sleepGoal: sleepGoal, weights: weights, calendar: calendar)
    }

    private static func score(day: Date, byDay: [Date: DayMetrics], sleepGoal: Double, weights: ScoreWeights,
                              calendar: Calendar) -> DayScore {
        var result = DayScore(day: day)
        let today = byDay[day] ?? DayMetrics(day: day)
        // previous[0] = hier, previous[1] = avant-hier…
        let previous = (1...30).map { byDay[calendar.day(-$0, from: day)] }

        let sleep = sleepScore(today: today, previous: previous.prefix(7).compactMap { $0?.bedtimeMinutes }, goal: sleepGoal)
        let recovery = recoveryScore(today: today, previous: previous.compactMap { $0 })
        let mind = mindScore(today.mood)
        let load = loadScore(loads: [today.trainingLoad] + previous.prefix(27).map { $0?.trainingLoad ?? 0 })

        for (kind, part) in [(SubscoreKind.sleep, sleep), (.recovery, recovery), (.mind, mind), (.load, load)] {
            result.subscores[kind] = part.value
            result.details[kind] = part.detail
        }

        result.calibrationDays = min(calibrationTarget, ([today] + previous.compactMap { $0 }).filter(\.hasBodyData).count)

        // Les poids des sous-scores absents sont répartis sur les présents.
        let weightSum = result.subscores.keys.reduce(0) { $0 + max(0, weights[$1]) }
        if result.subscores.isEmpty || weightSum == 0 {
            result.status = .noData
            result.explanation = "Pas encore de données pour aujourd'hui."
        } else if result.calibrationDays < calibrationTarget {
            result.status = .calibrating
            result.explanation = "Calibration en cours (\(result.calibrationDays)/\(calibrationTarget) jours)."
        } else {
            result.status = .ready
            let total = result.subscores.reduce(0) { $0 + $1.value * max(0, weights[$1.key]) } / weightSum
            result.total = total.clamped(0...100)
            result.explanation = explanation(for: result)
        }
        return result
    }

    // MARK: Sous-scores

    struct Part { var value: Double?; var detail: String }

    /// Durée (80 %) et régularité de l'heure de coucher (20 %).
    static func sleepScore(today: DayMetrics, previous: [Double], goal: Double) -> Part {
        guard let hours = today.sleepHours, goal > 0 else { return Part(value: nil, detail: "Pas de sommeil enregistré") }
        // 100 à l'objectif, 0 à la moitié de l'objectif.
        let duration = ((hours / goal - 0.5) / 0.5 * 100).clamped(0...100)
        var detail = "\(hours.hoursText) sur \(goal.hoursText)"
        guard let bedtime = today.bedtimeMinutes, previous.count >= 3, let mean = previous.mean else {
            return Part(value: duration, detail: detail)
        }
        let gap = abs(bedtime - mean)
        // Jusqu'à 15 min d'écart : parfait. 2 h ou plus : 0.
        let regularity = ((120 - gap) / 105 * 100).clamped(0...100)
        detail += gap <= 15 ? ", coucher régulier" : ", coucher décalé de \(Int(gap.rounded())) min"
        return Part(value: duration * 0.8 + regularity * 0.2, detail: detail)
    }

    /// VFC (65 %) et FC au repos (35 %), comparées à la base des 30 jours précédents.
    static func recoveryScore(today: DayMetrics, previous: [DayMetrics]) -> Part {
        let hrvBase = previous.compactMap(\.hrv)
        let hrBase = previous.compactMap(\.restingHR)
        var hrvPart: Double?
        var hrPart: Double?
        var details: [String] = []

        if let hrv = today.hrv, hrvBase.count >= 5, let mean = hrvBase.mean {
            // Écart-type plancher : évite qu'une base très stable amplifie une variation minime.
            let deviation = max(hrvBase.standardDeviation ?? 0, mean * 0.05, 1)
            hrvPart = (75 + (hrv - mean) / deviation * 20).clamped(0...100)
            details.append("VFC \(hrv.french()) ms (base \(mean.french()))")
        }
        if let hr = today.restingHR, hrBase.count >= 5, let mean = hrBase.mean {
            hrPart = (75 - (hr - mean) * 6).clamped(0...100)
            details.append("FC repos \(hr.french()) (base \(mean.french()))")
        }
        let value: Double? = switch (hrvPart, hrPart) {
        case let (hrv?, hr?): hrv * 0.65 + hr * 0.35
        case let (hrv?, nil): hrv
        case let (nil, hr?): hr
        case (nil, nil): nil
        }
        if value == nil {
            let measured = today.hrv != nil || today.restingHR != nil
            return Part(value: nil, detail: measured ? "Base personnelle en construction" : "Pas de VFC ni de FC au repos")
        }
        return Part(value: value, detail: details.joined(separator: ", "))
    }

    static func mindScore(_ valence: Double?) -> Part {
        guard let valence else { return Part(value: nil, detail: "Aucune humeur notée") }
        let label = switch valence {
        case ..<(-0.4): "Humeur basse"
        case ..<(-0.1): "Humeur plutôt basse"
        case ..<0.1: "Humeur neutre"
        case ..<0.4: "Humeur plutôt bonne"
        default: "Bonne humeur"
        }
        return Part(value: ((valence + 1) * 50).clamped(0...100), detail: label)
    }

    /// Ratio charge 7 jours / charge hebdo moyenne sur 28 jours. `loads[0]` = aujourd'hui.
    static func loadScore(loads: [Double]) -> Part {
        let acute = loads.prefix(7).reduce(0, +)
        let total = loads.prefix(28).reduce(0, +)
        guard total > 0 else { return Part(value: nil, detail: "Pas d'entraînement sur 28 jours") }
        // Lors d'une reprise de zéro, le ratio grimpe mécaniquement jusqu'à 4 et punirait
        // les premières séances. On attend d'avoir bougé 2 des 3 semaines précédentes.
        let activeWeeks = (1...3).count { week in loads.dropFirst(week * 7).prefix(7).contains { $0 > 0 } }
        guard activeWeeks >= 2 else { return Part(value: nil, detail: "Reprise en cours, charge pas encore évaluée") }
        let ratio = acute / (total / 4)
        let value: Double = switch ratio {
        case ..<0.8: 40 + ratio / 0.8 * 60
        case ...1.3: 100
        default: (100 - (ratio - 1.3) / 1.2 * 100).clamped(0...100)
        }
        let label = ratio < 0.8 ? "Charge basse" : ratio <= 1.3 ? "Charge idéale" : "Charge élevée"
        return Part(value: value, detail: "\(label) (ratio \(ratio.french(2)))")
    }

    // MARK: Phrase

    static func explanation(for score: DayScore) -> String {
        let good: [SubscoreKind: String] = [
            .sleep: "bon sommeil", .recovery: "bonne récupération", .mind: "bon moral", .load: "charge bien dosée"
        ]
        let bad: [SubscoreKind: String] = [
            .sleep: "sommeil insuffisant", .recovery: "récupération en baisse", .mind: "moral en baisse", .load: "charge mal équilibrée"
        ]
        let present = SubscoreKind.allCases.compactMap { kind in score.subscores[kind].map { (kind, $0) } }
        let best = present.filter { $0.1 >= 70 }.max { $0.1 < $1.1 }
        let worst = present.filter { $0.1 < ($0.0 == .mind ? 45 : 55) } // 50 = humeur neutre, pas basse
            .min { $0.1 < $1.1 }

        var text: String = switch (worst, best) {
        case let (worst?, best?): "\(bad[worst.0]!), mais \(good[best.0]!)"
        case let (worst?, nil): "\(bad[worst.0]!), vas-y doucement"
        case let (nil, best?): "\(good[best.0]!), rien d'alarmant"
        case (nil, nil): "forme correcte, sans point marquant"
        }
        text = text.prefix(1).uppercased() + text.dropFirst()
        if !score.missing.isEmpty {
            let names: [SubscoreKind: String] = [.sleep: "de sommeil", .recovery: "de récupération", .mind: "d'humeur", .load: "de charge"]
            text += " (sans données \(score.missing.compactMap { names[$0] }.formatted(.list(type: .or).locale(.french))))"
        }
        return text + "."
    }
}
