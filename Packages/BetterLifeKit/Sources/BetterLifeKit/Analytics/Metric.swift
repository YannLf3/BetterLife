import Foundation

public enum Metric: String, CaseIterable, Identifiable, Sendable {
    case score, sleep, hrv, restingHR, mood, workouts, energy, water, mindful, habits, steps, vo2max, weight

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .score: "Score"
        case .sleep: "Sommeil"
        case .hrv: "VFC"
        case .restingHR: "FC au repos"
        case .mood: "État d'esprit"
        case .workouts: "Entraînement"
        case .energy: "Énergie active"
        case .water: "Eau"
        case .mindful: "Pleine conscience"
        case .habits: "Habitudes"
        case .steps: "Pas"
        case .vo2max: "VO2 max"
        case .weight: "Poids"
        }
    }

    public var unit: String {
        switch self {
        case .score: "/100"
        case .sleep: "h"
        case .hrv: "ms"
        case .restingHR: "bpm"
        case .mood, .habits: "%"
        case .workouts, .mindful: "min"
        case .energy: "kcal"
        case .water: "L"
        case .steps: "pas"
        case .vo2max: "ml/kg/min"
        case .weight: "kg"
        }
    }

    public var symbol: String {
        switch self {
        case .score: "gauge.with.needle"
        case .sleep: "bed.double.fill"
        case .hrv: "waveform.path.ecg"
        case .restingHR: "heart.fill"
        case .mood: "brain.head.profile"
        case .workouts: "figure.run"
        case .energy: "flame.fill"
        case .water: "drop.fill"
        case .mindful: "leaf.fill"
        case .habits: "checklist"
        case .steps: "shoeprints.fill"
        case .vo2max: "lungs.fill"
        case .weight: "scalemass.fill"
        }
    }

    /// Les cumuls quotidiens se lisent en barres, les mesures en courbe.
    public var isCumulative: Bool { [.workouts, .energy, .water, .mindful, .steps].contains(self) }

    public var digits: Int { [.sleep, .water, .vo2max, .weight].contains(self) ? 1 : 0 }

    public func value(_ day: DayMetrics, score: DayScore?) -> Double? {
        switch self {
        case .score: score?.total
        case .sleep: day.sleepHours
        case .hrv: day.hrv
        case .restingHR: day.restingHR
        case .mood: day.mood.map { ($0 + 1) * 50 }
        case .workouts: day.workoutMinutes
        case .energy: day.activeEnergy
        case .water: day.waterLiters
        case .mindful: day.mindfulMinutes
        case .habits: day.habitCompletion.map { $0 * 100 }
        case .steps: day.steps
        case .vo2max: day.vo2Max
        case .weight: day.weightKg
        }
    }

    public func format(_ value: Double) -> String {
        self == .sleep ? value.hoursText : "\(value.french(digits)) \(unit)"
    }
}
