import BetterLifeKit
import SwiftUI

/// Question du soir : elle sert à vérifier que le score dit vrai.
struct CheckInCard: View {
    @Environment(AppModel.self) private var model

    static func isVisible(answered: Bool, now: Date = .now) -> Bool {
        answered || Calendar.betterLife.component(.hour, from: now) >= 17 || ProcessInfo.processInfo.arguments.contains("-uiTest")
    }

    var body: some View {
        let answer = model.checkIns[Calendar.betterLife.startOfDay(for: .now)]
        if Self.isVisible(answered: answer != nil) {
            Card {
                TileTitle("Ta forme réelle aujourd'hui", symbol: "hand.raised.fingers.spread.fill", color: Theme.habits)
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { value in
                        let isOn = answer == value
                        Button { model.saveCheckIn(value) } label: {
                            Text("\(value)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(isOn ? .black : .primary)
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(isOn ? AnyShapeStyle(Theme.habits.gradient) : AnyShapeStyle(.white.opacity(0.09)), in: .rect(cornerRadius: 14))
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("\(value) sur 5, \(CheckInText.labels[value - 1])")
                        .accessibilityIdentifier("checkIn-\(value)")
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                Text(answer.map { "\(CheckInText.labels[$0 - 1]). C'est noté." } ?? "De 1, à plat, à 5, au top. Sans regarder ton score.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .sensoryFeedback(.success, trigger: answer)
        }
    }
}

/// Le score face au ressenti, et la proposition de nouveaux poids.
struct ScoreTuningView: View {
    @Environment(AppModel.self) private var model
    @State private var outcome: ScoreTuner.Outcome?

    var body: some View {
        ThemedList(glow: Theme.habits) {
            Section {
                switch outcome {
                case nil: ProgressView()
                case .needsMoreDays(let count):
                    Text("Réponds chaque soir à « Ta forme réelle aujourd'hui ».").font(.system(.headline, design: .rounded))
                    ProgressView(value: Double(count), total: Double(ScoreTuner.minimumDays)) { Text("\(count) réponses sur \(ScoreTuner.minimumDays)") }.tint(Theme.habits)
                case .noVariation:
                    Text("Tes réponses se ressemblent trop pour comparer. Utilise toute l'échelle, de 1 à 5.")
                case .keep(let match):
                    Text("Tes réglages actuels te vont bien.").font(.system(.headline, design: .rounded))
                    LabeledContent("Accord avec ton ressenti", value: Self.words(match))
                case let .suggest(weights, match, newMatch):
                    Text("D'autres poids colleraient mieux à ton ressenti.").font(.system(.headline, design: .rounded))
                    LabeledContent("Accord aujourd'hui", value: Self.words(match))
                    LabeledContent("Accord avec la proposition", value: Self.words(newMatch))
                    ForEach(SubscoreKind.allCases) { kind in
                        LabeledContent {
                            Text("\(share(model.settings.weights, kind)) % → \(share(weights, kind)) %").monospacedDigit()
                                .accessibilityLabel("de \(share(model.settings.weights, kind)) à \(share(weights, kind)) pour cent")
                        } label: {
                            Label { Text(kind.title) } icon: { Image(systemName: kind.symbol).foregroundStyle(kind.color) }
                        }
                    }
                    Button("Utiliser ces poids") {
                        model.settings.weights = weights
                        outcome = .keep(match: newMatch)
                    }
                    .fontWeight(.semibold).disabled(model.settings.demoMode)
                }
            } header: {
                HStack { Text("Score et ressenti"); Spacer(); DemoBadge(isShort: true) }
            } footer: {
                Text("BetterLife compare ton score à tes réponses du soir. Il ne propose un changement que s'il se vérifie sur des jours mis de côté pour le test. Rien ne change sans ton accord, et tu peux revenir aux poids par défaut dans Réglages.")
            }
        }
        .navigationTitle("Score personnalisé")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let scores = model.scores, answers = model.checkIns, weights = model.settings.weights
            outcome = await Task.detached { ScoreTuner.evaluate(scores: scores, checkIns: answers, weights: weights) }.value
        }
    }

    private func share(_ weights: ScoreWeights, _ kind: SubscoreKind) -> Int {
        let sum = SubscoreKind.allCases.reduce(0) { $0 + weights[$1] }
        return sum > 0 ? Int((weights[kind] / sum * 100).rounded()) : 0
    }

    static func words(_ match: Double) -> String {
        let word = switch match {
        case ..<0.2: "faible"
        case ..<0.4: "moyen"
        case ..<0.6: "bon"
        default: "très bon"
        }
        return "\(word), \(Int((max(0, match) * 100).rounded())) sur 100"
    }
}
