import AppIntents
import BetterLifeKit

/// Siri et Raccourcis.
struct LogWaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Ajouter un verre d'eau"
    static let description = IntentDescription("Ajoute 25 cl d'eau dans Santé.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let model = AppModel.current, !model.settings.demoMode else {
            return .result(dialog: "Le mode démo est actif : rien n'a été enregistré.")
        }
        // Passe par la file d'attente : le verre n'est pas perdu si Santé refuse maintenant.
        try PendingWater.add(.init(liters: 0.25))
        await model.refresh()
        return .result(dialog: "25 centilitres ajoutés.")
    }
}

struct ScoreIntent: AppIntent {
    static let title: LocalizedStringResource = "Mon score de forme"
    static let description = IntentDescription("Donne ton score de forme du jour.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let snapshot = SharedStore.load(ScoreSnapshot.self, from: .snapshot), let total = snapshot.score.total else {
            return .result(dialog: "Ton score n'est pas encore prêt. Ouvre BetterLife.")
        }
        let prefix = snapshot.isDemo ? "En mode démo, " : snapshot.staleLabel(at: .now) == nil ? "" : "Dernier score connu : "
        return .result(dialog: "\(prefix)\(Int(total.rounded())) sur 100. \(snapshot.score.explanation)")
    }
}

struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Commencer ma séance"
    static let description = IntentDescription("Ouvre BetterLife et lance la séance conseillée du jour.")
    static let supportedModes: IntentModes = .foreground(.immediate)

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let model = AppModel.current else { return .result(dialog: "Ouvre BetterLife.") }
        if model.advice == nil { await model.refresh() }
        guard let plan = model.advice?.plan else { return .result(dialog: "Pas de séance conseillée aujourd'hui. Repose-toi.") }
        model.startWorkout(plan)
        return .result(dialog: "C'est parti : \(plan.name).")
    }
}

struct BetterLifeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogWaterIntent(), phrases: ["Ajoute un verre d'eau dans \(.applicationName)", "J'ai bu un verre d'eau dans \(.applicationName)"],
                    shortTitle: "Verre d'eau", systemImageName: "drop.fill")
        AppShortcut(intent: ScoreIntent(), phrases: ["Mon score \(.applicationName)", "Quel est mon score dans \(.applicationName)"],
                    shortTitle: "Mon score", systemImageName: "gauge.with.needle")
        AppShortcut(intent: StartWorkoutIntent(), phrases: ["Commence ma séance dans \(.applicationName)", "Lance ma séance \(.applicationName)"],
                    shortTitle: "Ma séance", systemImageName: "figure.run")
    }
}
