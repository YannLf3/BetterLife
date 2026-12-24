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

public extension Exercise {
    enum Category: String, CaseIterable, Sendable, Identifiable {
        case strength = "Renforcement", cardio = "Cardio", mobility = "Mobilité"
        public var id: String { rawValue }
    }

    var category: Category {
        switch id {
        case "jumping-jack", "mountain-climber", "high-knees", "burpee", "jump-squat", "march": .cardio
        case "stretch", "arm-circles", "good-morning", "forward-fold", "quad-stretch", "child-pose": .mobility
        default: .strength
        }
    }
}

public enum ExerciseLibrary {
    /// Variante suivante quand un exercice devient facile.
    private static let harderID = ["knee-pushup": "pushup", "pushup": "decline-pushup", "squat": "jump-squat",
                                   "glute-bridge": "single-leg-bridge", "crunch": "bicycle-crunch"]

    public static func harder(than id: String) -> Exercise? { harderID[id].flatMap(exercise) }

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
                 instructions: "Étire doucement jambes, dos et épaules, sans forcer."),
        Exercise(id: "decline-pushup", name: "Pompes déclinées", symbol: "figure.strengthtraining.traditional", kind: .reps, defaultTarget: 6, difficulty: 3,
                 instructions: "Pieds sur une chaise stable, mains au sol, corps gainé."),
        Exercise(id: "jump-squat", name: "Squats sautés", symbol: "figure.highintensity.intervaltraining", kind: .reps, defaultTarget: 8, difficulty: 3,
                 instructions: "Descends en squat, saute, puis amortis en pliant les genoux."),
        Exercise(id: "single-leg-bridge", name: "Pont sur une jambe", symbol: "figure.pilates", kind: .reps, defaultTarget: 8, difficulty: 2,
                 instructions: "Une jambe tendue, monte le bassin avec l'autre. Change de jambe à la moitié."),
        Exercise(id: "bicycle-crunch", name: "Crunchs vélo", symbol: "figure.core.training", kind: .reps, defaultTarget: 14, difficulty: 2,
                 instructions: "Rapproche le coude du genou opposé, en alternance, sans tirer sur la nuque."),
        Exercise(id: "march", name: "Marche sur place", symbol: "figure.walk", kind: .duration, defaultTarget: 40, difficulty: 1,
                 instructions: "Marche sur place en balançant les bras."),
        Exercise(id: "arm-circles", name: "Cercles de bras", symbol: "figure.arms.open", kind: .duration, defaultTarget: 30, difficulty: 1,
                 instructions: "Grands cercles lents, change de sens à la moitié."),
        Exercise(id: "good-morning", name: "Flexions du buste", symbol: "figure.flexibility", kind: .duration, defaultTarget: 30, difficulty: 1,
                 instructions: "Dos droit, penche le buste en reculant les fesses, puis remonte."),
        Exercise(id: "forward-fold", name: "Flexion avant", symbol: "figure.flexibility", kind: .duration, defaultTarget: 30, difficulty: 1,
                 instructions: "Laisse tomber le buste et les bras vers le sol, genoux souples."),
        Exercise(id: "quad-stretch", name: "Étirement des cuisses", symbol: "figure.cooldown", kind: .duration, defaultTarget: 40, difficulty: 1,
                 instructions: "Attrape une cheville derrière toi. Change de jambe à la moitié."),
        Exercise(id: "child-pose", name: "Posture de l'enfant", symbol: "figure.mind.and.body", kind: .duration, defaultTarget: 40, difficulty: 1,
                 instructions: "À genoux, assieds-toi sur les talons et allonge les bras devant toi.")
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func exercise(_ id: String) -> Exercise? { byID[id] }
}
