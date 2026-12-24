import Foundation

public struct Exercise: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable { case reps, duration }

    public var id: String
    public var name: String
    public var symbol: String
    public var kind: Kind
    public var defaultTarget: Int
    /// De 1 (facile) à 3 (difficile).
    public var difficulty: Int
    public var instructions: String

    public var unit: String { kind == .reps ? "répétitions" : "secondes" }
}

public enum ExerciseLibrary {
    public static let all: [Exercise] = [
        Exercise(id: "squat", name: "Squats", symbol: "figure.strengthtraining.functional", kind: .reps, defaultTarget: 10, difficulty: 1,
                 instructions: "Pieds largeur d'épaules, descends les fesses en arrière, dos droit, talons au sol."),
        Exercise(id: "knee-pushup", name: "Pompes sur les genoux", symbol: "figure.strengthtraining.traditional", kind: .reps, defaultTarget: 8, difficulty: 1,
                 instructions: "Genoux au sol, corps aligné des genoux aux épaules, coudes à 45°."),
        Exercise(id: "pushup", name: "Pompes", symbol: "figure.strengthtraining.traditional", kind: .reps, defaultTarget: 8, difficulty: 2,
                 instructions: "Mains sous les épaules, corps gainé, descends la poitrine près du sol."),
        Exercise(id: "lunge", name: "Fentes alternées", symbol: "figure.step.training", kind: .reps, defaultTarget: 12, difficulty: 2,
                 instructions: "Grand pas en avant, les deux genoux à 90°, buste droit. Compte chaque jambe."),
        Exercise(id: "plank", name: "Gainage", symbol: "figure.core.training", kind: .duration, defaultTarget: 30, difficulty: 1,
                 instructions: "Sur les avant-bras, corps droit, fesses ni hautes ni basses. Respire."),
        Exercise(id: "side-plank", name: "Gainage latéral", symbol: "figure.core.training", kind: .duration, defaultTarget: 30, difficulty: 2,
                 instructions: "Sur un avant-bras, bassin haut. Change de côté à la moitié du temps."),
        Exercise(id: "glute-bridge", name: "Pont fessier", symbol: "figure.pilates", kind: .reps, defaultTarget: 12, difficulty: 1,
                 instructions: "Sur le dos, pieds au sol, monte le bassin et serre les fessiers en haut."),
        Exercise(id: "crunch", name: "Crunchs", symbol: "figure.core.training", kind: .reps, defaultTarget: 12, difficulty: 1,
                 instructions: "Sur le dos, décolle les épaules sans tirer sur la nuque."),
        Exercise(id: "superman", name: "Superman", symbol: "figure.flexibility", kind: .duration, defaultTarget: 20, difficulty: 1,
                 instructions: "Sur le ventre, lève bras et jambes, regard vers le sol."),
        Exercise(id: "jumping-jack", name: "Jumping jacks", symbol: "figure.mixed.cardio", kind: .duration, defaultTarget: 30, difficulty: 1,
                 instructions: "Écarte bras et jambes en sautant, réception souple."),
        Exercise(id: "mountain-climber", name: "Mountain climbers", symbol: "figure.climbing", kind: .duration, defaultTarget: 20, difficulty: 2,
                 instructions: "En position de pompe, ramène les genoux vers la poitrine en alternance."),
        Exercise(id: "high-knees", name: "Montées de genoux", symbol: "figure.run", kind: .duration, defaultTarget: 20, difficulty: 2,
                 instructions: "Cours sur place, genoux à hauteur de hanches."),
        Exercise(id: "chair", name: "Chaise au mur", symbol: "figure.cooldown", kind: .duration, defaultTarget: 30, difficulty: 2,
                 instructions: "Dos contre le mur, cuisses parallèles au sol."),
        Exercise(id: "dips", name: "Dips sur chaise", symbol: "figure.strengthtraining.functional", kind: .reps, defaultTarget: 8, difficulty: 2,
                 instructions: "Mains sur une chaise stable, descends en pliant les coudes vers l'arrière."),
        Exercise(id: "burpee", name: "Burpees", symbol: "figure.highintensity.intervaltraining", kind: .reps, defaultTarget: 6, difficulty: 3,
                 instructions: "Squat, planche, retour en squat, saut. Garde un rythme régulier."),
        Exercise(id: "stretch", name: "Étirements", symbol: "figure.cooldown", kind: .duration, defaultTarget: 60, difficulty: 1,
                 instructions: "Étire doucement jambes, dos et épaules, sans forcer.")
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func exercise(_ id: String) -> Exercise? { byID[id] }
}
