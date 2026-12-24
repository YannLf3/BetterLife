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
    @Environment(\.dynamicTypeSize) private var typeSize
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
            Text(title).lineLimit(typeSize.isAccessibilitySize ? 3 : 1).multilineTextAlignment(.leading).minimumScaleFactor(0.8)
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

/// Liste aux couleurs de l'app.
struct ThemedList<Content: View>: View {
    var glow = Theme.sleep
    @ViewBuilder var content: Content
    var body: some View {
        List { Group { content }.listRowBackground(Theme.tile) }
            .scrollContentBackground(.hidden)
            .background { ScreenGlow(color: glow) }
    }
}

/// Page défilante faite de tuiles.
struct TilePage<Content: View>: View {
    var glow = Theme.sleep
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(spacing: 14) { content }.padding(.horizontal).padding(.bottom)
        }
        .background { ScreenGlow(color: glow) }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(.title3, design: .rounded, weight: .bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Gros bouton coloré, texte sombre pour le contraste.
struct BigButtonStyle: ButtonStyle {
    var color = Theme.load
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(color.gradient.opacity(isEnabled ? 1 : 0.4), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct Stat: View {
    let title: String
    let value: String
    var color = Color.primary
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(color).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Variation colorée : verte si elle va dans le bon sens.
struct ChangeLabel: View {
    let change: Double
    let isGood: Bool?
    var body: some View {
        let color: Color = abs(change) < 3 ? .secondary : isGood.map { $0 ? Theme.load : Theme.recovery } ?? .secondary
        Label("\(change.rounded() > 0 ? "+" : "")\((change.rounded() + 0).french()) %", systemImage: abs(change) < 3 ? "equal" : change > 0 ? "arrow.up.right" : "arrow.down.right")
            .font(.system(.footnote, design: .rounded, weight: .semibold)).foregroundStyle(color)
    }
}

struct FlowLayout: Layout {
    var spacing = 8.0
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        place(subviews, width: proposal.width ?? 320).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, point) in zip(subviews, place(subviews, width: bounds.width).points) {
            view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }
    private func place(_ subviews: Subviews, width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x = 0.0, y = 0.0, line = 0.0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += line + spacing; line = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            line = max(line, size.height)
        }
        return (points, CGSize(width: width, height: y + line))
    }
}
