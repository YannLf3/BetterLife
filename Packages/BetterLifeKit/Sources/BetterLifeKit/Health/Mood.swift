import Foundation

/// Un état d'esprit noté dans BetterLife, enregistré dans Santé.
public struct MoodEntry: Equatable, Sendable {
    public var date: Date
    /// De -1 (très désagréable) à 1 (très agréable).
    public var valence: Double
    public var labels: [String]
    public var causes: [String]

    public init(date: Date = .now, valence: Double, labels: [String], causes: [String]) {
        self.date = date
        self.valence = valence
        self.labels = labels
        self.causes = causes
    }

    /// Émotions proposées selon l'humeur choisie : une liste courte suffit.
    public static func suggestedLabels(for valence: Double) -> [String] {
        switch valence {
        case ..<(-0.15): ["Stressé", "Vidé", "Triste", "Anxieux", "Irrité", "Frustré", "Débordé", "Déçu", "Seul", "En colère"]
        case ..<0.15: ["Calme", "Indifférent", "Satisfait", "Vidé", "Apaisé", "Surpris"]
        default: ["Heureux", "Calme", "Content", "Fier", "Confiant", "Reconnaissant", "Enthousiaste", "Joyeux", "Soulagé", "Apaisé"]
        }
    }

    public static let suggestedCauses = ["Travail", "Famille", "Amis", "Couple", "Sport", "Santé", "Loisirs", "Temps pour soi", "Tâches", "Études", "Argent", "Météo"]
}

public enum MoodAnalyzer {
    public struct Item: Identifiable, Equatable, Sendable {
        public var name: String
        public var count: Int
        /// Humeur moyenne des jours concernés, de -1 à 1.
        public var averageMood: Double
        public var id: String { name }
    }

    /// Étiquettes ou causes les plus fréquentes, avec l'humeur moyenne de ces jours-là.
    public static func ranking(_ days: [DayMetrics], _ key: KeyPath<DayMetrics, [String]?>) -> [Item] {
        var moods: [String: [Double]] = [:]
        for day in days {
            guard let mood = day.mood else { continue }
            for name in Set(day[keyPath: key] ?? []) { moods[name, default: []].append(mood) }
        }
        return moods.map { Item(name: $0.key, count: $0.value.count, averageMood: $0.value.mean ?? 0) }
            .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
    }
}

public enum JournalPrompt {
    private static let all = [
        "Qu'est-ce qui t'a fait du bien aujourd'hui ?", "De quoi es-tu fier aujourd'hui ?", "Qu'est-ce qui t'a pesé, et pourquoi ?",
        "Pour quoi es-tu reconnaissant ce soir ?", "Qu'est-ce que tu ferais autrement demain ?", "Quel moment veux-tu garder de cette journée ?",
        "Comment ton corps se sent-il ce soir ?", "Qui t'a apporté quelque chose aujourd'hui ?", "Quelle petite victoire as-tu eue ?",
        "Qu'est-ce qui te ferait du bien demain ?"
    ]

    /// Une question par jour, la même toute la journée.
    public static func question(for date: Date = .now, calendar: Calendar = .betterLife) -> String {
        all[(calendar.ordinality(of: .day, in: .era, for: date) ?? 0) % all.count]
    }
}
