import Foundation

/// Programme de reprise sur 8 semaines, à partir des séances fournies.
public enum ReturnProgram {
    public struct Session: Hashable, Sendable {
        public var planID: UUID
        public var rounds: Int
    }

    public struct Week: Identifiable, Sendable {
        public var number: Int
        public var title: String
        public var focus: String
        public var sessions: [Session]
        public var id: Int { number }
    }

    private static func s(_ plan: Int, _ rounds: Int) -> Session { Session(planID: DefaultPlans.all[plan - 1].id, rounds: rounds) }

    // Montée douce : jamais plus d'un paramètre qui change, et deux semaines allégées (4 et 8).
    public static let weeks: [Week] = [
        Week(number: 1, title: "Reprendre", focus: "Apprendre les gestes, sans forcer.", sessions: [s(1, 2), s(1, 2)]),
        Week(number: 2, title: "S'installer", focus: "Trois petits rendez-vous dans la semaine.", sessions: [s(1, 2), s(1, 2), s(1, 2)]),
        Week(number: 3, title: "Souffler", focus: "Un peu de cardio entre deux séances de renforcement.", sessions: [s(1, 3), s(3, 2), s(1, 3)]),
        Week(number: 4, title: "Récupérer", focus: "Semaine légère : le corps assimile.", sessions: [s(1, 2), s(3, 2)]),
        Week(number: 5, title: "Construire", focus: "Premières séances corps entier.", sessions: [s(2, 2), s(3, 3), s(1, 3)]),
        Week(number: 6, title: "Renforcer", focus: "Deux séances corps entier complètes.", sessions: [s(2, 3), s(3, 3), s(2, 3)]),
        Week(number: 7, title: "Confirmer", focus: "La plus grosse semaine du programme.", sessions: [s(2, 3), s(3, 4), s(2, 3)]),
        Week(number: 8, title: "Savourer", focus: "Semaine légère, puis on regarde le chemin parcouru.", sessions: [s(2, 2), s(1, 3)])
    ]

    /// Semaine en cours, ou `nil` avant le début et après la fin.
    public static func week(on date: Date, start: Date, calendar: Calendar = .betterLife) -> Week? {
        let days = calendar.daysBetween(calendar.startOfWeek(for: start), date)
        guard days >= 0, days / 7 < weeks.count else { return nil }
        return weeks[days / 7]
    }

    /// Début proposé : ce lundi si la semaine commence, sinon lundi prochain.
    public static func suggestedStart(now: Date = .now, calendar: Calendar = .betterLife) -> Date {
        let monday = calendar.startOfWeek(for: now)
        return calendar.daysBetween(monday, now) == 0 ? monday : calendar.day(7, from: monday)
    }
}

public struct PlannedDay: Identifiable, Sendable {
    public var date: Date
    /// Séance prévue ce jour-là.
    public var plan: WorkoutPlan?
    public var isDone: Bool
    public var id: Date { date }
}

public enum WeekPlanner {
    /// Les 7 jours de la semaine de `date`, avec les séances prévues et faites.
    public static func week(of date: Date, settings: AppSettings, plans: [WorkoutPlan], workoutDates: [Date],
                            calendar: Calendar = .betterLife) -> [PlannedDay] {
        let monday = calendar.startOfWeek(for: date)
        let days = (0..<7).map { calendar.day($0, from: monday) }
        let done = Set(workoutDates.map { calendar.startOfDay(for: $0) })
        let training = days.filter { settings.trainingDays.contains(calendar.component(.weekday, from: $0)) }

        var planned: [Date: WorkoutPlan] = [:]
        if let start = settings.programStart, let week = ReturnProgram.week(on: date, start: start, calendar: calendar) {
            for (day, session) in zip(training, week.sessions) {
                guard var plan = plans.first(where: { $0.id == session.planID }) ?? DefaultPlans.all.first(where: { $0.id == session.planID }) else { continue }
                plan.rounds = session.rounds
                planned[day] = plan
            }
        } else if !plans.isEmpty {
            // Sans programme : les séances tournent d'une semaine à l'autre.
            let offset = (calendar.ordinality(of: .weekOfYear, in: .era, for: monday) ?? 0) * training.count
            for (index, day) in training.enumerated() { planned[day] = plans[(offset + index) % plans.count] }
        }
        return days.map { PlannedDay(date: $0, plan: planned[$0], isDone: done.contains($0)) }
    }
}
