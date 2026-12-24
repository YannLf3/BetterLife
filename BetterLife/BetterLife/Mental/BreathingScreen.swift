import BetterLifeKit
import SwiftUI

struct BreathingScreen: View {
    var minutes = 2
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date.now

    var body: some View {
        let end = start.addingTimeInterval(Double(minutes) * 60)
        VStack(spacing: 40) {
            Spacer()
            BreathingFlower(start: start).frame(maxWidth: 300)
            Text(timerInterval: start...end, countsDown: true).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit()
            Spacer()
            Button("Terminer") { finish(at: .now) }.buttonStyle(BigButtonStyle(color: Theme.sleep))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ScreenGlow(color: Theme.sleep) }
        .task {
            UIApplication.shared.isIdleTimerDisabled = true
            defer { UIApplication.shared.isIdleTimerDisabled = false }
            // Un repère discret à chaque changement de souffle.
            while !Task.isCancelled, Date.now < end {
                let elapsed = Date.now.timeIntervalSince(start).truncatingRemainder(dividingBy: BreathingRhythm.cycle)
                let next = elapsed < BreathingRhythm.inhale ? BreathingRhythm.inhale : BreathingRhythm.cycle
                try? await Task.sleep(for: .seconds(next - elapsed + 0.02))
                if !Task.isCancelled { Haptics.play(.click) }
            }
            if !Task.isCancelled { finish(at: end) }
        }
    }

    private func finish(at end: Date) {
        Haptics.play(.success)
        let start = start
        Task { await model.saveBreathing(start: start, end: end) }
        dismiss()
    }
}
