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
        .fullScreenCover(isPresented: .constant(!model.settings.onboardingDone)) { OnboardingView() }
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
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.settings.demoMode {
            Label("DÉMO : données fictives", systemImage: "theatermasks.fill")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(.yellow.opacity(0.25), in: .capsule)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}
