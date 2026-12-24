import BetterLifeKit
import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var isWorking = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "heart.text.square.fill").font(.system(size: 52)).foregroundStyle(.tint).accessibilityHidden(true)
                        Text("Bienvenue dans BetterLife").font(.title.bold()).fixedSize(horizontal: false, vertical: true)
                        Text("Ton score de forme du jour, à partir de ton sommeil, ta récupération, ton humeur et tes entraînements.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }
                Section("Tes objectifs") { GoalFields(settings: $model.settings) }
                Section {
                    Button { finish(demo: false) } label: { Text("Autoriser Santé et commencer").frame(maxWidth: .infinity).fontWeight(.semibold) }
                    Button { finish(demo: true) } label: { Text("Essayer avec des données de démo").frame(maxWidth: .infinity) }
                } footer: {
                    Text("""
                    Dans les écrans Santé qui suivent :
                    1. « Sélectionner les rubriques », puis « Continuer » tout en bas.
                    2. « Toutes les données enregistrées et futures », puis « Autoriser ».
                    Tes données restent sur tes appareils.
                    """)
                }
                .disabled(isWorking)
            }
        }
        .interactiveDismissDisabled()
    }

    private func finish(demo: Bool) {
        isWorking = true
        Task {
            await model.finishOnboarding(demo: demo)
            isWorking = false
        }
    }
}
