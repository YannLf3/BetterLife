import BetterLifeKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            Tab("Aujourd'hui", systemImage: "gauge.with.needle", value: .today) { TodayView() }
            Tab("Analyses", systemImage: "chart.xyaxis.line", value: .analytics) { AnalyticsView() }
            Tab("Séances", systemImage: "figure.run", value: .workouts) { WorkoutsView() }
            Tab("Habitudes", systemImage: "checklist", value: .habits) { HabitsView() }
            Tab("Réglages", systemImage: "gearshape", value: .settings) { SettingsView() }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: .constant(model.workout.stage != .idle)) { PlayerView().tint(Theme.sleep) }
        .fullScreenCover(isPresented: .constant(!model.settings.onboardingDone)) { OnboardingView().tint(Theme.sleep) }
        .tint(Theme.sleep)
        .alert("BetterLife", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .onOpenURL { url in
            // Tap sur un widget : betterlife://score
            guard url.host() == "score" else { return }
            model.selectedTab = .today
            model.showScoreDetail = true
        }
    }
}

struct DemoBadge: View {
    /// Version courte, pour les titres de section.
    var isShort = false
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.settings.demoMode {
            Label(isShort ? "DÉMO" : "DÉMO : données fictives", systemImage: "theatermasks.fill")
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .tint(.white)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Theme.mind.opacity(0.25), in: .rect(cornerRadius: 16))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityLabel("DÉMO : données fictives")
        }
    }
}
