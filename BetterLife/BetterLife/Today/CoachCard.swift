import BetterLifeKit
import SwiftUI

struct CoachCard: View {
    let advice: CoachAdvice
    @Environment(AppModel.self) private var model
    @State private var isBreathing = false

    private var style: (symbol: String, color: Color) {
        switch advice.kind {
        case .go: ("bolt.fill", Theme.load)
        case .light: ("leaf.fill", Theme.mind)
        case .rest: ("moon.zzz.fill", Theme.sleep)
        case .done: ("checkmark.seal.fill", Theme.load)
        }
    }

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    TileTitle("Conseil du jour", symbol: style.symbol, color: style.color)
                    Text(advice.title).font(.system(.title3, design: .rounded, weight: .bold))
                    Text(advice.text).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let step = advice.plan?.steps.first {
                    ExerciseFigure(exerciseID: step.exerciseID, color: style.color).frame(width: 84)
                }
            }
            if let plan = advice.plan {
                Button { model.startWorkout(plan) } label: { Label("Commencer · \(plan.estimatedMinutes) min", systemImage: "play.fill") }
                    .buttonStyle(BigButtonStyle(color: style.color))
            } else if advice.kind == .rest {
                Button { isBreathing = true } label: { Label("Respirer 2 minutes", systemImage: "wind") }
                    .buttonStyle(BigButtonStyle(color: style.color))
            }
        }
        .fullScreenCover(isPresented: $isBreathing) { BreathingScreen() }
    }
}
