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

/// Anneau de progression avec le score au centre.
public struct ScoreRing: View {
    let score: DayScore?
    let lineWidth: CGFloat

    public init(score: DayScore?, lineWidth: CGFloat = 16) {
        self.score = score
        self.lineWidth = lineWidth
    }

    public var body: some View {
        let calibrating = score?.status == .calibrating
        let fraction = calibrating
            ? Double(score?.calibrationDays ?? 0) / Double(ScoreEngine.calibrationTarget)
            : (score?.total ?? 0) / 100
        ZStack {
            Circle().stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(calibrating ? Color.accentColor : DayScore.color(for: score?.total),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if calibrating, let score {
                VStack(spacing: 0) {
                    Text("\(score.calibrationDays)/\(ScoreEngine.calibrationTarget)").font(.system(.title, design: .rounded, weight: .bold))
                    Text("jours").font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                Text(score?.total.map { "\(Int($0.rounded()))" } ?? "–")
                    .font(.system(size: 200, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.05)
                    .lineLimit(1)
                    .padding(lineWidth * 1.6)
                    .contentTransition(.numericText())
            }
        }
        .padding(lineWidth / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score?.accessibilityText ?? "Pas encore de score")
    }
}
