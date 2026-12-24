import SwiftUI

/// Signature de BetterLife : une fleur à quatre pétales, un par sous-score.
/// Chaque pétale se remplit du centre vers la pointe. Volontairement différent
/// des anneaux d'activité d'Apple, réservés à Bouger / M'entraîner / Me lever.
public struct ScoreBloom: View {
    let score: DayScore?
    let showsTotal: Bool
    /// De 0 à 1 : permet d'animer l'ouverture.
    let progress: Double

    public init(score: DayScore?, showsTotal: Bool = true, progress: Double = 1) {
        self.score = score
        self.showsTotal = showsTotal
        self.progress = progress
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let core = showsTotal ? size * 0.40 : 0
            ZStack {
                ForEach(Array(SubscoreKind.allCases.enumerated()), id: \.element) { index, kind in
                    let petal = Petal(index: index, gap: size * 0.03)
                    let value = ((score?.subscores[kind] ?? 0) / 100).clamped(0...1) * progress
                    petal.fill(kind.color.opacity(0.18))
                    petal.fill(kind.color.gradient)
                        .mask { Circle().frame(width: reach(value, size: size, core: core), height: reach(value, size: size, core: core)) }
                }
                if showsTotal {
                    Circle().fill(Theme.background).frame(width: core, height: core)
                    center.frame(width: core * 0.8, height: core * 0.8)
                }
            }
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score?.accessibilityText ?? "Pas encore de score")
    }

    /// Diamètre du disque qui révèle le pétale : 0 = bord du cœur, 1 = pointe.
    private func reach(_ value: Double, size: CGFloat, core: CGFloat) -> CGFloat {
        guard value > 0 else { return 0 }
        return core + (size * Petal.reach - core) * value
    }

    @ViewBuilder private var center: some View {
        if let score, score.status == .calibrating {
            VStack(spacing: 0) {
                Text("\(score.calibrationDays)/\(ScoreEngine.calibrationTarget)").font(.system(size: 40, weight: .bold, design: .rounded))
                Text("jours").font(.caption2).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.3)
        } else {
            Text(score?.total.map { "\(Int(($0 * progress).rounded()))" } ?? "–")
                .font(.system(size: 120, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.05)
                .lineLimit(1)
                .contentTransition(.numericText())
        }
    }
}

/// Goutte arrondie dont la pointe regarde le centre. 0 = haut gauche, 1 = haut droite, 2 = bas gauche, 3 = bas droite.
public struct Petal: Shape {
    /// Distance du centre à la pointe d'un pétale, en part de la largeur totale (diamètre).
    static let reach: CGFloat = 1.22

    let index: Int
    let gap: CGFloat

    public init(index: Int, gap: CGFloat) { self.index = index; self.gap = gap }

    public func path(in rect: CGRect) -> Path {
        let side = (rect.width - gap) / 2
        let round = side / 2, tip = side * 0.12
        let isRight = index % 2 == 1, isBottom = index >= 2
        let frame = CGRect(x: isRight ? rect.maxX - side : rect.minX, y: isBottom ? rect.maxY - side : rect.minY, width: side, height: side)
        return UnevenRoundedRectangle(
            topLeadingRadius: isRight && isBottom ? tip : round,
            bottomLeadingRadius: isRight && !isBottom ? tip : round,
            bottomTrailingRadius: !isRight && !isBottom ? tip : round,
            topTrailingRadius: !isRight && isBottom ? tip : round,
            style: .circular
        ).path(in: frame)
    }
}
