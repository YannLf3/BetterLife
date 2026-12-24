import Foundation
import Testing
@testable import BetterLifeKit

private let calendar = Calendar.betterLife
/// Un lundi.
private let monday = calendar.startOfWeek(for: Date(timeIntervalSince1970: 1_800_000_000))

private func score(_ total: Double?, recovery: Double = 80) -> DayScore {
    var score = DayScore(day: monday)
    score.total = total
    score.subscores = [.recovery: recovery]
    return score
}

@Test func warmupIsAddedAndOptional() {
    let plan = DefaultPlans.all[0]
    #expect(plan.phases.first?.section == .warmup)
    #expect(plan.phases.last?.section == .cooldown)
    var bare = plan
    bare.hasWarmup = false
    #expect(bare.phases.allSatisfy { $0.section == .main })
    #expect(plan.phases.allSatisfy { if case .exercise(let step) = $0.kind { step.exercise != nil } else { true } })
}

@Test func masteredExerciseBecomesHarder() {
    let step = WorkoutStep(exerciseID: "knee-pushup", target: 15)
    let plan = WorkoutPlan(name: "T", rounds: 1, steps: [step])
    let result = WorkoutResult(date: monday, planID: plan.id, planName: "T", durationSeconds: 1,
                               steps: [StepResult(stepID: step.id, exerciseID: "knee-pushup", round: 1, target: 15, done: 15)], feeling: 2, healthKitID: nil)
    let adjusted = ProgressionEngine.adjust(plan: plan, after: result, lastIncrease: [:])
    #expect(adjusted.plan.steps[0].exerciseID == "pushup")
    #expect(adjusted.plan.steps[0].target == 8)
    #expect(adjusted.adjustments.first?.newExerciseID == "pushup")
}

@Test func recordsIgnoreFirstTime() {
    func result(_ done: Int, day: Int) -> WorkoutResult {
        WorkoutResult(date: calendar.day(day, from: monday), planID: UUID(), planName: "T", durationSeconds: 1,
                      steps: [StepResult(stepID: UUID(), exerciseID: "squat", round: 1, target: 10, done: done)], feeling: 3, healthKitID: nil)
    }
    let first = result(10, day: 0), second = result(12, day: 2), third = result(12, day: 4)
    #expect(PersonalRecords.beaten(by: first, previous: []).isEmpty)
    #expect(PersonalRecords.beaten(by: second, previous: [first]).map(\.value) == [12])
    #expect(PersonalRecords.beaten(by: third, previous: [first, second]).isEmpty)
    #expect(PersonalRecords.all([third, second, first]).first?.date == second.date)
}

@Test func programCoversEightWeeks() {
    #expect(TrainingProgram.week(on: calendar.day(-1, from: monday), start: monday) == nil)
    #expect(TrainingProgram.week(on: monday, start: monday)?.number == 1)
    #expect(TrainingProgram.week(on: calendar.day(55, from: monday), start: monday)?.number == 8)
    #expect(TrainingProgram.week(on: calendar.day(56, from: monday), start: monday) == nil)
    #expect(TrainingProgram.suggestedStart(now: monday) == monday)
    #expect(TrainingProgram.suggestedStart(now: calendar.day(1, from: monday)) == calendar.day(7, from: monday))
}

@Test func plannerPlacesProgramSessions() {
    var settings = AppSettings()
    settings.trainingDays = [2, 4, 7]
    settings.programStart = monday
    let week = WeekPlanner.week(of: monday, settings: settings, plans: DefaultPlans.all, workoutDates: [monday.addingTimeInterval(3600)])
    #expect(week.count == 7)
    #expect(week.filter { $0.plan != nil }.count == 2) // semaine 1 : deux séances
    #expect(week[0].isDone)
    settings.programStart = nil
    #expect(WeekPlanner.week(of: monday, settings: settings, plans: DefaultPlans.all, workoutDates: []).filter { $0.plan != nil }.count == 3)
    #expect(WeekPlanner.week(of: monday, settings: settings, plans: [], workoutDates: []).allSatisfy { $0.plan == nil })
}

@Test func adviceFollowsScore() {
    let plan = DefaultPlans.all[1]
    let day = PlannedDay(date: monday, plan: plan, isDone: false)
    #expect(Coach.advice(score: score(85), today: day, lightPlan: nil).kind == .go)
    let light = Coach.advice(score: score(60), today: day, lightPlan: nil)
    #expect(light.kind == .light)
    #expect(light.plan?.rounds == plan.rounds - 1)
    #expect(Coach.advice(score: score(80, recovery: 20), today: day, lightPlan: nil).kind == .rest)
    #expect(Coach.advice(score: score(nil), today: day, lightPlan: nil).plan == plan)
    #expect(Coach.advice(score: score(20), today: PlannedDay(date: monday, plan: plan, isDone: true), lightPlan: nil).kind == .done)
}

@Test func streakSurvivesTodayNotDoneYet() {
    let days = [-3, -2, -1].map { calendar.day($0, from: monday) }
    #expect(HabitStats.currentStreak(days, today: monday) == 3)
    #expect(HabitStats.currentStreak(days + [monday], today: monday) == 4)
    #expect(HabitStats.currentStreak([calendar.day(-2, from: monday)], today: monday) == 0)
    #expect(HabitStats.bestStreak(days) == 3)
}

@Test func stageHoursStayInsideTheNight() {
    let night = DateInterval(start: monday, duration: 8 * 3600)
    let segments = [SleepSegment(stage: .deep, interval: DateInterval(start: monday.addingTimeInterval(-3600), duration: 2 * 3600)),
                    SleepSegment(stage: .deep, interval: DateInterval(start: monday, duration: 3600)),
                    SleepSegment(stage: .awake, interval: DateInterval(start: monday.addingTimeInterval(9 * 3600), duration: 600))]
    let hours = SleepAnalyzer.stageHours(segments, during: night)
    #expect(hours[.deep] == 1)
    #expect(hours[.awake] == nil)
}

@Test func moodRankingAveragesDays() {
    let days = [(0.5, ["Sport"]), (0.3, ["Sport", "Amis"]), (-0.4, ["Travail"])].enumerated().map { index, item in
        var day = DayMetrics(day: calendar.day(index, from: monday))
        day.mood = item.0
        day.moodCauses = item.1
        return day
    }
    let ranking = MoodAnalyzer.ranking(days, \.moodCauses)
    #expect(ranking.first?.name == "Sport")
    #expect(abs((ranking.first?.averageMood ?? 0) - 0.4) < 0.001)
    #expect(ranking.count == 3)
}

@Test func pendingWaterCountsOnlyToday() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var old = PendingWater.Glass(liters: 0.5)
    old.date = calendar.day(-1, from: monday)
    var new = PendingWater.Glass(liters: 0.25)
    new.date = monday
    try PendingWater.add(old, in: folder)
    try PendingWater.add(new, in: folder)
    let snapshot = WaterSnapshot(day: monday, liters: 1, goal: 2, isDemo: false)
    #expect(PendingWater.total(snapshot: snapshot, now: monday, in: folder) == 1.25)
    PendingWater.remove(new, in: folder)
    #expect(PendingWater.total(snapshot: snapshot, now: monday, in: folder) == 1)
    #expect(PendingWater.total(snapshot: snapshot, now: calendar.day(1, from: monday), in: folder) == 0)
}

/// Réglages et séances enregistrés par la version précédente : rien ne doit être perdu.
@Test func oldFilesStillDecode() throws {
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"waterGoalLiters":3,"reminders":{"waterEnabled":true,"waterStartHour":8,"waterEndHour":20,"waterIntervalHours":2,"bedtimeEnabled":false,"bedtimeMinutes":1350,"moodEnabled":false,"moodMinutes":1260,"weeklyReportEnabled":true}}"#.utf8))
    #expect(settings.waterGoalLiters == 3)
    #expect(settings.reminders.waterStartHour == 8)
    #expect(settings.trainingDays == [2, 4, 7])
    let plan = try JSONDecoder().decode(WorkoutPlan.self, from: Data(#"{"id":"B377E411-0000-4000-8000-000001000000","name":"A","rounds":2,"steps":[]}"#.utf8))
    #expect(plan.hasWarmup == nil)
}

@Test func weeklyTrend() {
    let points = (0..<28).map { TrendPoint(day: calendar.day($0, from: monday), value: $0 < 14 ? 10 : 20) }
    #expect(Trend.weekly(points).map(\.value) == [10, 10, 20, 20])
    #expect(Trend.change(points) == 100)
}

@Test func everyExerciseHasItsOwnFigure() {
    #expect(Set(ExerciseLibrary.all.map(\.id)).subtracting(FigureMotion.knownIDs).isEmpty)
}

@Test func breathingOpensThenCloses() {
    #expect(BreathingRhythm.openness(0) == 0)
    #expect(BreathingRhythm.openness(4) == 1)
    #expect(BreathingRhythm.isInhaling(3.9))
    #expect(!BreathingRhythm.isInhaling(4.1))
    #expect(BreathingRhythm.openness(9.999) < 0.01)
}
