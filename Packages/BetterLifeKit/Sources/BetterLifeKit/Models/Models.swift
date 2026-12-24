import Foundation
import SwiftData

// Les listes sont stockées en JSON (`Data`) : schéma stable et migrations simples.

@Model public final class DailyScore {
    @Attribute(.unique) public var day: Date
    public var total: Double?
    public var data: Data

    public init(_ score: DayScore) {
        day = score.day
        total = score.total
        data = (try? JSONEncoder().encode(score)) ?? Data()
    }

    public var score: DayScore? { try? JSONDecoder().decode(DayScore.self, from: data) }
}

@Model public final class WeeklyReport {
    @Attribute(.unique) public var weekStart: Date
    public var text: String
    public var isAI: Bool
    public var createdAt: Date

    public init(weekStart: Date, text: String, isAI: Bool, createdAt: Date = .now) {
        self.weekStart = weekStart
        self.text = text
        self.isAI = isAI
        self.createdAt = createdAt
    }
}

@Model public final class WorkoutTemplate {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var rounds: Int
    public var order: Int
    public var stepsData: Data
    /// `nil` = oui (séances créées avant cette option).
    public var hasWarmup: Bool?

    public init(_ plan: WorkoutPlan, order: Int) {
        id = plan.id
        name = plan.name
        rounds = plan.rounds
        self.order = order
        stepsData = (try? JSONEncoder().encode(plan.steps)) ?? Data()
        hasWarmup = plan.hasWarmup
    }

    public var plan: WorkoutPlan {
        get { WorkoutPlan(id: id, name: name, rounds: rounds, steps: (try? JSONDecoder().decode([WorkoutStep].self, from: stepsData)) ?? [], hasWarmup: hasWarmup) }
        set {
            name = newValue.name
            rounds = newValue.rounds
            stepsData = (try? JSONEncoder().encode(newValue.steps)) ?? stepsData
            hasWarmup = newValue.hasWarmup
        }
    }
}

@Model public final class WorkoutLog {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var data: Data

    public init(_ result: WorkoutResult) {
        id = result.id
        date = result.date
        data = (try? JSONEncoder().encode(result)) ?? Data()
    }

    public var result: WorkoutResult? { try? JSONDecoder().decode(WorkoutResult.self, from: data) }
}

/// Un ajustement automatique de la difficulté.
@Model public final class ProgressionEntry {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var exerciseID: String
    public var planName: String
    public var from: Int
    public var to: Int
    public var newExerciseID: String?

    public init(_ adjustment: Adjustment) {
        id = adjustment.id
        date = adjustment.date
        exerciseID = adjustment.exerciseID
        planName = adjustment.planName
        from = adjustment.from
        to = adjustment.to
        newExerciseID = adjustment.newExerciseID
    }

    public var adjustment: Adjustment {
        Adjustment(id: id, date: date, exerciseID: exerciseID, planName: planName, from: from, to: to, newExerciseID: newExerciseID)
    }
}

@Model public final class JournalEntry {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var text: String
    /// Question du soir à laquelle répond la note.
    public var prompt: String?

    public init(id: UUID = UUID(), date: Date = .now, text: String, prompt: String? = nil) {
        self.id = id
        self.date = date
        self.text = text
        self.prompt = prompt
    }
}

@Model public final class Habit {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var symbol: String
    public var isBoolean: Bool
    public var goal: Double
    public var unit: String
    public var isActive: Bool
    public var order: Int

    public init(id: UUID = UUID(), name: String, symbol: String, isBoolean: Bool, goal: Double = 1, unit: String = "", isActive: Bool = true, order: Int = 0) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.isBoolean = isBoolean
        self.goal = goal
        self.unit = unit
        self.isActive = isActive
        self.order = order
    }
}

@Model public final class HabitLog {
    /// « habitude|jour » : une seule valeur par habitude et par jour.
    @Attribute(.unique) public var key: String
    public var habitID: UUID
    public var day: Date
    public var value: Double

    public init(habitID: UUID, day: Date, value: Double) {
        key = Self.key(habitID, day)
        self.habitID = habitID
        self.day = day
        self.value = value
    }

    public static func key(_ habitID: UUID, _ day: Date) -> String {
        "\(habitID.uuidString)|\(Int(day.timeIntervalSince1970))"
    }
}

@Model public final class Badge {
    @Attribute(.unique) public var id: String
    public var date: Date

    public init(id: String, date: Date = .now) {
        self.id = id
        self.date = date
    }
}

/// Forme réellement ressentie un jour, de 1 à 5.
@Model public final class CheckIn {
    @Attribute(.unique) public var day: Date
    public var value: Int

    public init(day: Date, value: Int) {
        self.day = day
        self.value = value
    }
}

public enum Database {
    public static let schema = Schema([DailyScore.self, WeeklyReport.self, WorkoutTemplate.self, WorkoutLog.self,
                                       ProgressionEntry.self, JournalEntry.self, Habit.self, HabitLog.self, Badge.self, CheckIn.self])

    /// Base dans l'App Group : elle survit à une réinstallation par-dessus depuis Xcode.
    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            : ModelConfiguration(schema: schema, url: AppGroup.containerURL.appending(path: "BetterLife.store"), cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
