import SwiftUI

/// Couleurs vives sur fond noir, dans l'esprit de l'app Forme.
public enum Theme {
    public static let sleep = Color(red: 0.49, green: 0.45, blue: 1)
    public static let recovery = Color(red: 1, green: 0.22, blue: 0.40)
    public static let mind = Color(red: 0.16, green: 0.90, blue: 0.87)
    public static let load = Color(red: 0.70, green: 1, blue: 0.16)
    public static let water = Color(red: 0.24, green: 0.72, blue: 1)
    public static let habits = Color(red: 0.80, green: 0.45, blue: 1)
    public static let tile = Color(white: 0.11)
}

/// Quatre anneaux concentriques, un par sous-score, avec le score total au centre.
public struct ScoreRings: View {
    let score: DayScore?
    let lineWidth: CGFloat
    let showsTotal: Bool
    /// De 0 à 1 : permet d'animer le remplissage à l'apparition.
    let progress: Double

    public init(score: DayScore?, lineWidth: CGFloat = 16, showsTotal: Bool = true, progress: Double = 1) {
        self.score = score
        self.lineWidth = lineWidth
        self.showsTotal = showsTotal
        self.progress = progress
    }

    private var gap: CGFloat { max(1, lineWidth * 0.16) }

    public var body: some View {
        ZStack {
            ForEach(Array(SubscoreKind.allCases.enumerated()), id: \.element) { index, kind in
                ring(kind).padding(CGFloat(index) * (lineWidth + gap) + lineWidth / 2)
            }
            if showsTotal {
                center.padding(CGFloat(SubscoreKind.allCases.count) * (lineWidth + gap) + 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score?.accessibilityText ?? "Pas encore de score")
    }

    private func ring(_ kind: SubscoreKind) -> some View {
        let fraction = ((score?.subscores[kind] ?? 0) / 100).clamped(0...1) * progress
        return ZStack {
            Circle().stroke(kind.color.opacity(0.2), lineWidth: lineWidth)
            if fraction > 0 {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(kind.color.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
    }

    @ViewBuilder private var center: some View {
        if let score, score.status == .calibrating {
            VStack(spacing: 0) {
                Text("\(score.calibrationDays)/\(ScoreEngine.calibrationTarget)").font(.system(.title, design: .rounded, weight: .bold))
                Text("jours").font(.caption2).foregroundStyle(.secondary)
            }
        } else {
            Text(score?.total.map { "\(Int(($0 * progress).rounded()))" } ?? "–")
                .font(.system(size: 120, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.05)
                .lineLimit(1)
                .contentTransition(.numericText())
        }
    }
}
