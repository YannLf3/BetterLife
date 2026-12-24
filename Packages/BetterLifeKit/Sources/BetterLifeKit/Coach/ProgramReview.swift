import Foundation

/// Avant / après d'un cycle d'entraînement.
public struct ProgramReview: Sendable {
    public struct Row: Identifiable, Sendable {
        public var metric: Metric
        public var before: Double
        public var after: Double
        public var id: String { metric.rawValue }
    }
    public struct ExerciseRow: Identifiable, Sendable {
        public var exerciseID: String
        public var before: Int
        public var after: Int
        public var id: String { exerciseID }
    }

    public var sessionsDone: Int
    public var sessionsPlanned: Int
    public var rows: [Row]
    public var exercises: [ExerciseRow]

    /// `nil` avant 4 semaines : trop tôt pour comparer.
    public init?(run: ProgramRun, metrics: [DayMetrics], results: [WorkoutResult], workoutDates: [Date], now: Date = .now,
                 calendar: Calendar = .betterLife) {
        let start = calendar.startOfWeek(for: run.start)
        let weeks = TrainingProgram.weeks(run.goal)
        let end = min(calendar.day(weeks.count * 7, from: start), calendar.day(1, from: now))
        guard calendar.daysBetween(start, end) >= 28 else { return nil }

        func mean(_ metric: Metric, _ from: Date, _ to: Date) -> Double? {
            metrics.filter { $0.day >= from && $0.day < to }.compactMap { metric.value($0, score: nil) }.mean
        }
        rows = [Metric.vo2max, .restingHR, .hrv, .sleep, .mood].compactMap { metric in
            // La VO2 max est rarement mesurée : fenêtre plus large.
            let isRare = metric == .vo2max
            guard let before = mean(metric, calendar.day(isRare ? -30 : -14, from: start), calendar.day(isRare ? 14 : 7, from: start)),
                  let after = mean(metric, calendar.day(isRare ? -21 : -14, from: end), end) else { return nil }
            return Row(metric: metric, before: before, after: after)
        }

        let middle = calendar.day(14, from: start)
        func best(_ from: Date, _ to: Date) -> [String: Int] {
            results.filter { $0.date >= from && $0.date < to }.flatMap(\.steps).reduce(into: [:]) { $0[$1.exerciseID] = max($0[$1.exerciseID] ?? 0, $1.done) }
        }
        let early = best(start, middle), late = best(middle, end)
        exercises = early.compactMap { id, value in late[id].map { ExerciseRow(exerciseID: id, before: value, after: $0) } }
            .filter { $0.before > 0 }.sorted { $0.exerciseID < $1.exerciseID }

        let days = Set(workoutDates.filter { $0 >= start && $0 < end }.map { calendar.startOfDay(for: $0) })
        sessionsDone = days.count
        sessionsPlanned = weeks.prefix((calendar.daysBetween(start, end) + 6) / 7).reduce(0) { $0 + $1.sessions.count }
    }
}
