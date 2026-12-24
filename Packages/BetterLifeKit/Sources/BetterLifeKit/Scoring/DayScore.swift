import Foundation

public enum SubscoreKind: String, Codable, CaseIterable, Sendable, Identifiable, CodingKeyRepresentable {
    case sleep, recovery, mind, load

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .sleep: "Sommeil"
        case .recovery: "Récupération"
        case .mind: "État d'esprit"
        case .load: "Charge"
        }
    }

    public var symbol: String {
        switch self {
        case .sleep: "bed.double.fill"
        case .recovery: "heart.fill"
        case .mind: "brain.head.profile"
        case .load: "figure.run"
        }
    }
}

public struct ScoreWeights: Codable, Equatable, Sendable {
    public var sleep = 30.0
    public var recovery = 35.0
    public var mind = 15.0
    public var load = 20.0

    public init() {}

    public subscript(kind: SubscoreKind) -> Double {
        get {
            switch kind {
            case .sleep: sleep
            case .recovery: recovery
            case .mind: mind
            case .load: load
            }
        }
        set {
            switch kind {
            case .sleep: sleep = newValue
            case .recovery: recovery = newValue
            case .mind: mind = newValue
            case .load: load = newValue
            }
        }
    }
}

/// Résultat du calcul pour un jour.
public struct DayScore: Codable, Equatable, Sendable, Identifiable {
    public enum Status: String, Codable, Sendable { case noData, calibrating, ready }

    public var day: Date
    public var status = Status.noData
    public var total: Double?
    public var subscores: [SubscoreKind: Double] = [:]
    /// Jours d'historique disponibles, sur les 7 nécessaires.
    public var calibrationDays = 0
    public var explanation = ""
    /// Détail chiffré par sous-score, y compris la raison d'une absence.
    public var details: [SubscoreKind: String] = [:]

    public var id: Date { day }
    public var missing: [SubscoreKind] { SubscoreKind.allCases.filter { subscores[$0] == nil } }

    public var weakest: (kind: SubscoreKind, value: Double)? {
        subscores.min { $0.value < $1.value }.map { ($0.key, $0.value) }
    }

    public init(day: Date) { self.day = day }
}
