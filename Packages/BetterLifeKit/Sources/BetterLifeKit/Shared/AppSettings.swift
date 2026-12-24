import Foundation

/// Réglages de l'utilisateur, stockés en JSON dans l'App Group.
public struct AppSettings: Codable, Equatable, Sendable {
    public var sleepGoalHours = 8.0
    public var waterGoalLiters = 2.0
    public var weeklySessionsGoal = 3
    public var weights = ScoreWeights()
    public var demoMode = false
    public var onboardingDone = false
    public var voiceEnabled = true
    /// Date de première utilisation : badges et niveaux comptent à partir d'ici.
    public var startDate = Date.now
    public var reminders = ReminderSettings()
    /// Jours de sport prévus (1 = dimanche, 2 = lundi… comme `Calendar`).
    public var trainingDays: Set<Int> = [2, 4, 7]
    /// Lundi de la première semaine du programme de reprise.
    public var programStart: Date?
    public var programGoal = TrainingGoal.restart
    /// Cycles précédents, pour revoir leur bilan.
    public var pastPrograms: [ProgramRun] = []

    public var currentProgram: ProgramRun? { programStart.map { ProgramRun(goal: programGoal, start: $0) } }

    public init() {}

    // Décodage tolérant : un réglage ajouté plus tard prend sa valeur par défaut.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        sleepGoalHours = try c.decodeIfPresent(Double.self, forKey: .sleepGoalHours) ?? d.sleepGoalHours
        waterGoalLiters = try c.decodeIfPresent(Double.self, forKey: .waterGoalLiters) ?? d.waterGoalLiters
        weeklySessionsGoal = try c.decodeIfPresent(Int.self, forKey: .weeklySessionsGoal) ?? d.weeklySessionsGoal
        weights = try c.decodeIfPresent(ScoreWeights.self, forKey: .weights) ?? d.weights
        demoMode = try c.decodeIfPresent(Bool.self, forKey: .demoMode) ?? d.demoMode
        onboardingDone = try c.decodeIfPresent(Bool.self, forKey: .onboardingDone) ?? d.onboardingDone
        voiceEnabled = try c.decodeIfPresent(Bool.self, forKey: .voiceEnabled) ?? d.voiceEnabled
        startDate = try c.decodeIfPresent(Date.self, forKey: .startDate) ?? d.startDate
        reminders = try c.decodeIfPresent(ReminderSettings.self, forKey: .reminders) ?? d.reminders
        trainingDays = try c.decodeIfPresent(Set<Int>.self, forKey: .trainingDays) ?? d.trainingDays
        programStart = try c.decodeIfPresent(Date.self, forKey: .programStart)
        programGoal = try c.decodeIfPresent(TrainingGoal.self, forKey: .programGoal) ?? d.programGoal
        pastPrograms = try c.decodeIfPresent([ProgramRun].self, forKey: .pastPrograms) ?? d.pastPrograms
    }
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var waterEnabled = false
    public var waterStartHour = 9
    public var waterEndHour = 20
    public var waterIntervalHours = 2
    public var bedtimeEnabled = false
    /// Minutes depuis minuit.
    public var bedtimeMinutes = 22 * 60 + 30
    public var moodEnabled = false
    public var moodMinutes = 21 * 60
    public var weeklyReportEnabled = true
    public var workoutEnabled = false
    public var workoutMinutes = 18 * 60

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ReminderSettings()
        waterEnabled = try c.decodeIfPresent(Bool.self, forKey: .waterEnabled) ?? d.waterEnabled
        waterStartHour = try c.decodeIfPresent(Int.self, forKey: .waterStartHour) ?? d.waterStartHour
        waterEndHour = try c.decodeIfPresent(Int.self, forKey: .waterEndHour) ?? d.waterEndHour
        waterIntervalHours = try c.decodeIfPresent(Int.self, forKey: .waterIntervalHours) ?? d.waterIntervalHours
        bedtimeEnabled = try c.decodeIfPresent(Bool.self, forKey: .bedtimeEnabled) ?? d.bedtimeEnabled
        bedtimeMinutes = try c.decodeIfPresent(Int.self, forKey: .bedtimeMinutes) ?? d.bedtimeMinutes
        moodEnabled = try c.decodeIfPresent(Bool.self, forKey: .moodEnabled) ?? d.moodEnabled
        moodMinutes = try c.decodeIfPresent(Int.self, forKey: .moodMinutes) ?? d.moodMinutes
        weeklyReportEnabled = try c.decodeIfPresent(Bool.self, forKey: .weeklyReportEnabled) ?? d.weeklyReportEnabled
        workoutEnabled = try c.decodeIfPresent(Bool.self, forKey: .workoutEnabled) ?? d.workoutEnabled
        workoutMinutes = try c.decodeIfPresent(Int.self, forKey: .workoutMinutes) ?? d.workoutMinutes
    }
}

/// Lecture et écriture de petits fichiers JSON dans le conteneur App Group.
public enum SharedStore {
    public enum File: String {
        case settings = "settings.json"
        case snapshot = "snapshot.json"
        case watchPayload = "watch-payload.json"
        case water = "water.json"
        case workoutCheckpoint = "workout-checkpoint.json"
    }

    public static func load<T: Decodable>(_ type: T.Type, from file: File) -> T? {
        guard let data = try? Data(contentsOf: url(file)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    public static func save(_ value: some Encodable, to file: File) throws {
        try JSONEncoder().encode(value).write(to: url(file), options: .atomic)
    }

    public static func delete(_ file: File) { try? FileManager.default.removeItem(at: url(file)) }

    private static func url(_ file: File) -> URL {
        AppGroup.containerURL.appending(path: file.rawValue)
    }
}
