import Foundation

public struct Correlation: Equatable, Sendable {
    public static let minimumDays = 14

    public var coefficient: Double
    public var count: Int

    /// Pearson. `nil` sous 14 paires, ou si une des deux séries ne varie pas.
    public init?(_ pairs: [(x: Double, y: Double)]) {
        guard pairs.count >= Self.minimumDays,
              let meanX = pairs.map(\.x).mean, let meanY = pairs.map(\.y).mean else { return nil }
        var xy = 0.0, xx = 0.0, yy = 0.0
        for pair in pairs {
            xy += (pair.x - meanX) * (pair.y - meanY)
            xx += (pair.x - meanX) * (pair.x - meanX)
            yy += (pair.y - meanY) * (pair.y - meanY)
        }
        guard xx > 1e-12, yy > 1e-12 else { return nil }
        coefficient = (xy / (xx * yy).squareRoot()).clamped(-1...1)
        count = pairs.count
    }

    public var sentence: String {
        let strength = switch abs(coefficient) {
        case ..<0.2: ""
        case ..<0.4: "faible"
        case ..<0.6: "modérée"
        case ..<0.8: "forte"
        default: "très forte"
        }
        guard !strength.isEmpty else { return "Pas de corrélation notable" }
        return "Corrélation \(strength) \(coefficient > 0 ? "positive" : "négative")"
    }
}
