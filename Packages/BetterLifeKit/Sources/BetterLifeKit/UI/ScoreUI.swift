import SwiftUI

public extension SubscoreKind {
    var color: Color {
        switch self {
        case .sleep: Theme.sleep
        case .recovery: Theme.recovery
        case .mind: Theme.mind
        case .load: Theme.load
        }
    }
}

public extension DayScore {
    static func color(for value: Double?) -> Color {
        guard let value else { return .secondary }
        return value >= 70 ? .green : value >= 45 ? .yellow : .orange
    }

    /// Texte lu par VoiceOver.
    var accessibilityText: String {
        guard let total else { return explanation }
        return "Score de forme \(Int(total.rounded())) sur 100. \(explanation)"
    }
}
