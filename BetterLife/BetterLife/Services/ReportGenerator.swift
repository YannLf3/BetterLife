import BetterLifeKit
import Foundation
import FoundationModels

/// Bilan rédigé par l'IA locale d'Apple si elle est disponible, sinon par règles.
enum ReportGenerator {
    static func generate(for recap: WeeklyRecap) async -> (text: String, isAI: Bool) {
        let fallback = (RuleBasedReport.text(for: recap), false)
        let model = SystemLanguageModel.default
        guard case .available = model.availability, model.supportsLocale(.french) else { return fallback }
        do {
            let session = LanguageModelSession(instructions: """
            Tu rédiges le bilan hebdomadaire de forme d'une personne qui reprend le sport.
            Écris en français, tutoie, ton bienveillant et simple, 5 à 8 phrases, sans titre ni liste.
            Utilise uniquement les chiffres fournis, n'en invente aucun.
            Une FC au repos qui baisse est plutôt bon signe.
            Ne donne aucun conseil médical et aucun diagnostic.
            """)
            let response = try await session.respond(to: "Voici les données de la semaine :\n\(recap.promptText)\n\nRédige le bilan.")
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? fallback : (text, true)
        } catch {
            return fallback
        }
    }
}
