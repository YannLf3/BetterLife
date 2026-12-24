import Foundation
import SwiftData

/// Sauvegarde JSON complète. `metrics` (données Santé) est exporté pour analyse, jamais réimporté.
public struct Backup: Codable {
    public struct Report: Codable { var weekStart: Date; var text: String; var isAI: Bool; var createdAt: Date }
    public struct Journal: Codable { var id: UUID; var date: Date; var text: String; var prompt: String? }
    public struct HabitItem: Codable {
        var id: UUID; var name: String; var symbol: String; var isBoolean: Bool
        var goal: Double; var unit: String; var isActive: Bool; var order: Int
    }
    public struct HabitValue: Codable { var habitID: UUID; var day: Date; var value: Double }
    public struct BadgeItem: Codable { var id: String; var date: Date }

    public struct CheckInItem: Codable { var day: Date; var value: Int }

    public var version = 1
    public var exportedAt = Date.now
    public var settings: AppSettings
    public var metrics: [DayMetrics]
    public var scores: [DayScore]
    public var reports: [Report]
    public var plans: [WorkoutPlan]
    public var workouts: [WorkoutResult]
    public var adjustments: [Adjustment]
    public var journal: [Journal]
    public var habits: [HabitItem]
    public var habitValues: [HabitValue]
    public var badges: [BadgeItem]
    public var checkIns: [CheckInItem]?

    public init(context: ModelContext, settings: AppSettings, metrics: [DayMetrics]) throws {
        self.settings = settings
        self.metrics = metrics
        scores = try context.fetch(FetchDescriptor<DailyScore>(sortBy: [SortDescriptor(\.day)])).compactMap(\.score)
        reports = try context.fetch(FetchDescriptor<WeeklyReport>()).map { Report(weekStart: $0.weekStart, text: $0.text, isAI: $0.isAI, createdAt: $0.createdAt) }
        plans = try context.fetch(FetchDescriptor<WorkoutTemplate>(sortBy: [SortDescriptor(\.order)])).map(\.plan)
        workouts = try context.fetch(FetchDescriptor<WorkoutLog>(sortBy: [SortDescriptor(\.date)])).compactMap(\.result)
        adjustments = try context.fetch(FetchDescriptor<ProgressionEntry>(sortBy: [SortDescriptor(\.date)])).map(\.adjustment)
        journal = try context.fetch(FetchDescriptor<JournalEntry>(sortBy: [SortDescriptor(\.date)])).map { Journal(id: $0.id, date: $0.date, text: $0.text, prompt: $0.prompt) }
        habits = try context.fetch(FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.order)])).map {
            HabitItem(id: $0.id, name: $0.name, symbol: $0.symbol, isBoolean: $0.isBoolean, goal: $0.goal, unit: $0.unit, isActive: $0.isActive, order: $0.order)
        }
        habitValues = try context.fetch(FetchDescriptor<HabitLog>()).map { HabitValue(habitID: $0.habitID, day: $0.day, value: $0.value) }
        badges = try context.fetch(FetchDescriptor<Badge>()).map { BadgeItem(id: $0.id, date: $0.date) }
        checkIns = try context.fetch(FetchDescriptor<CheckIn>(sortBy: [SortDescriptor(\.day)])).map { CheckInItem(day: $0.day, value: $0.value) }
    }

    /// Fusionne la sauvegarde : met à jour ce qui existe, ajoute le reste, ne supprime rien.
    public func restore(into context: ModelContext) throws {
        // Les attributs uniques font d'une insertion une mise à jour si l'identifiant existe.
        scores.forEach { context.insert(DailyScore($0)) }
        reports.forEach { context.insert(WeeklyReport(weekStart: $0.weekStart, text: $0.text, isAI: $0.isAI, createdAt: $0.createdAt)) }
        plans.enumerated().forEach { context.insert(WorkoutTemplate($0.element, order: $0.offset)) }
        workouts.forEach { context.insert(WorkoutLog($0)) }
        adjustments.forEach { context.insert(ProgressionEntry($0)) }
        journal.forEach { context.insert(JournalEntry(id: $0.id, date: $0.date, text: $0.text, prompt: $0.prompt)) }
        habits.forEach {
            context.insert(Habit(id: $0.id, name: $0.name, symbol: $0.symbol, isBoolean: $0.isBoolean, goal: $0.goal,
                                 unit: $0.unit, isActive: $0.isActive, order: $0.order))
        }
        habitValues.forEach { context.insert(HabitLog(habitID: $0.habitID, day: $0.day, value: $0.value)) }
        badges.forEach { context.insert(Badge(id: $0.id, date: $0.date)) }
        checkIns?.forEach { context.insert(CheckIn(day: $0.day, value: $0.value)) }
        try context.save()
    }

    /// Version sans rien de ce qui vient de Santé : le dossier choisi peut être dans iCloud,
    /// et Apple interdit d'y ranger des données de santé. L'app relit Santé après une restauration.
    public func withoutHealthData() -> Backup {
        var copy = self
        copy.metrics = []
        copy.scores = []
        copy.reports = []
        return copy
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Backup.self, from: data)
    }
}

public enum CSVExporter {
    /// Une ligne par jour. Séparateur « ; » et virgule décimale : s'ouvre directement dans Excel ou Numbers en français.
    public static func csv(metrics: [DayMetrics], scores: [DayScore], calendar: Calendar = .betterLife) -> String {
        let scoreByDay = Dictionary(scores.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        let header = ["date"] + Metric.allCases.map { "\($0.title) (\($0.unit))" } + ["Séances"]
        let rows = metrics.sorted { $0.day < $1.day }.map { day -> String in
            let parts = calendar.dateComponents([.year, .month, .day], from: day.day)
            let date = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            let values = Metric.allCases.map { metric in
                metric.value(day, score: scoreByDay[day.day]).map { String(format: "%.2f", $0).replacingOccurrences(of: ".", with: ",") } ?? ""
            }
            return ([date] + values + ["\(day.workoutCount)"]).joined(separator: ";")
        }
        return ([header.joined(separator: ";")] + rows).joined(separator: "\n") + "\n"
    }
}
