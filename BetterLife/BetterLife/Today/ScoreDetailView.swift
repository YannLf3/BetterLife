import BetterLifeKit
import SwiftUI

struct ScoreDetailView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ThemedList {
            if let score = model.today {
                Section {
                    HStack(spacing: 16) {
                        ScoreBloom(score: score).frame(width: 96, height: 96)
                        Text(score.explanation).font(.headline)
                    }
                    if model.settings.demoMode { DemoBadge() }
                }
                ForEach(SubscoreKind.allCases) { kind in
                    Section {
                        SubscoreRow(kind: kind, score: score)
                        Text(score.details[kind] ?? "Pas de données")
                        LabeledContent("Poids dans le score", value: weight(kind, in: score))
                    } footer: {
                        Text(Self.explanations[kind] ?? "")
                    }
                }
                Section {
                    NavigationLink { ScoreTuningView() } label: { Label("Score personnalisé", systemImage: "slider.horizontal.3") }
                } footer: {
                    Text("BetterLife n'est pas un dispositif médical. Le score est une estimation à partir de tes données Santé. Pour toute question de santé, parle à un médecin.")
                }
            } else {
                ContentUnavailableView("Pas encore de score", systemImage: "gauge.with.needle")
            }
        }
        .navigationTitle("Détail du score")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Poids réel, après répartition des sous-scores manquants.
    private func weight(_ kind: SubscoreKind, in score: DayScore) -> String {
        guard score.subscores[kind] != nil else { return "réparti sur les autres" }
        let sum = score.subscores.keys.reduce(0) { $0 + model.settings.weights[$1] }
        return sum > 0 ? "\((model.settings.weights[kind] / sum * 100).french()) %" : "–"
    }

    private static let explanations: [SubscoreKind: String] = [
        .sleep: "Durée par rapport à ton objectif, et régularité de l'heure de coucher sur 7 jours.",
        .recovery: "Variabilité cardiaque de la nuit et fréquence cardiaque au repos, comparées à ta base des 30 derniers jours.",
        .mind: "Moyenne des états d'esprit notés dans Pleine conscience sur les dernières 24 h.",
        .load: "Charge des 7 derniers jours par rapport à ta moyenne hebdomadaire sur 28 jours. Idéal entre 0,8 et 1,3."
    ]
}
