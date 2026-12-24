import SwiftUI

/// Rythme de respiration : 4 s d'inspiration, 6 s d'expiration.
public enum BreathingRhythm {
    public static let inhale = 4.0, exhale = 6.0
    public static var cycle: Double { inhale + exhale }

    public static func isInhaling(_ elapsed: Double) -> Bool { elapsed.truncatingRemainder(dividingBy: cycle) < inhale }

    /// Ouverture de la fleur, de 0 à 1.
    public static func openness(_ elapsed: Double) -> Double {
        let position = max(0, elapsed).truncatingRemainder(dividingBy: cycle)
        let t = position < inhale ? position / inhale : 1 - (position - inhale) / exhale
        return t * t * (3 - 2 * t)
    }
}

/// Le symbole de BetterLife : quatre pétales, quatre dimensions de la forme.
public struct BrandFlower: View {
    public init() {}
    public var body: some View {
        ZStack {
            ForEach(Array(SubscoreKind.allCases.enumerated()), id: \.element) { index, kind in
                GeometryReader { Petal(index: index, gap: $0.size.width * 0.05).fill(kind.color.gradient) }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// La fleur de BetterLife s'ouvre à l'inspiration et se referme à l'expiration.
public struct BreathingFlower: View {
    let start: Date
    public init(start: Date) { self.start = start }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            let elapsed = context.date.timeIntervalSince(start)
            let openness = BreathingRhythm.openness(elapsed)
            ZStack {
                ForEach(Array(SubscoreKind.allCases.enumerated()), id: \.element) { index, kind in
                    GeometryReader { proxy in
                        Petal(index: index, gap: proxy.size.width * 0.03).fill(kind.color.gradient)
                    }
                }
                .scaleEffect(0.42 + 0.58 * openness)
                .rotationEffect(.degrees(openness * 45))
                .opacity(0.65 + 0.35 * openness)
                Text(BreathingRhythm.isInhaling(elapsed) ? "Inspire" : "Expire")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.black.opacity(0.55), in: .capsule)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
