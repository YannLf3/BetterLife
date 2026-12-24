import BetterLifeKit
import SwiftUI

/// Tuile sombre arrondie, brique de base de tous les écrans.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.tile, in: .rect(cornerRadius: 22, style: .continuous))
    }
}

struct TileTitle: View {
    let title: String
    let symbol: String
    let color: Color

    init(_ title: String, symbol: String, color: Color) {
        self.title = title
        self.symbol = symbol
        self.color = color
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            Text(title).lineLimit(1).minimumScaleFactor(0.8)
        }
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .foregroundStyle(color)
    }
}

/// Fond bleu nuit avec un halo coloré en haut de l'écran.
struct ScreenGlow: View {
    let color: Color
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(colors: [color.opacity(0.20), .clear], center: .init(x: 0.5, y: 0.22), startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.6), value: color)
    }
}

/// Léger enfoncement au toucher.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

enum MoodText {
    static func label(_ valence: Double?) -> String? {
        guard let valence else { return nil }
        return switch valence {
        case ..<(-0.4): "Désagréable"
        case ..<(-0.1): "Plutôt désagréable"
        case ..<0.1: "Neutre"
        case ..<0.4: "Plutôt agréable"
        default: "Agréable"
        }
    }
}
