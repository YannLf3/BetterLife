import BetterLifeKit
import SwiftData
import SwiftUI

@main
struct BetterLifeApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Créé ici, et pas dans une vue : iOS peut lancer l'app en arrière-plan
        // (nouvelles données Santé, message de la montre) sans afficher d'écran.
        let model = AppModel()
        _model = State(initialValue: model)
        AppModel.current = model
        model.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, .french)
                .modelContainer(model.container)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.becameActive() } }
        }
    }
}
