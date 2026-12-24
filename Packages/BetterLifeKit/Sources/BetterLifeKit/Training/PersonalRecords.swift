import Foundation

public struct PersonalRecord: Identifiable, Equatable, Sendable {
    public var exerciseID: String
    public var value: Int
    public var date: Date
    public var id: String { exerciseID }

    public init(exerciseID: String, value: Int, date: Date) {
        self.exerciseID = exerciseID
        self.value = value
        self.date = date
    }
}

public enum PersonalRecords {
    /// Meilleure série par exercice, à la date où elle a été atteinte la première fois.
    public static func all(_ results: [WorkoutResult]) -> [PersonalRecord] {
        var best: [String: PersonalRecord] = [:]
        for result in results.sorted(by: { $0.date < $1.date }) {
            for step in result.steps where step.done > (best[step.exerciseID]?.value ?? 0) {
                best[step.exerciseID] = PersonalRecord(exerciseID: step.exerciseID, value: step.done, date: result.date)
            }
        }
        return best.values.sorted { ($1.date, $0.exerciseID) < ($0.date, $1.exerciseID) }
    }

    /// Records battus par `result`. Une première fois n'est pas un record.
    public static func beaten(by result: WorkoutResult, previous: [WorkoutResult]) -> [PersonalRecord] {
        let old = Dictionary(uniqueKeysWithValues: all(previous.filter { $0.id != result.id && $0.date < result.date }).map { ($0.exerciseID, $0.value) })
        return all([result]).filter { record in old[record.exerciseID].map { record.value > $0 } ?? false }
    }
}
