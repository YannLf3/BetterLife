import Foundation
import Testing
@testable import BetterLifeKit

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let step = WorkoutStep(exerciseID: "squat", target: 10, restSeconds: 30)
private let plank = WorkoutStep(exerciseID: "plank", target: 30, restSeconds: 30)
private let plan = WorkoutPlan(name: "Test", rounds: 2, steps: [step, plank], hasWarmup: false)

private func result(done: Int, feeling: Int, target: Int = 10) -> WorkoutResult {
    WorkoutResult(date: now, planID: plan.id, planName: plan.name, durationSeconds: 600, steps: (1...2).map {
        StepResult(stepID: step.id, exerciseID: "squat", round: $0, target: target, done: done)
    }, feeling: feeling, healthKitID: nil)
}

@Test func phasesHaveNoTrailingRest() {
    #expect(plan.phases.count == 7)
    #expect(plan.phases.last?.kind == .exercise(plank))
    #expect(plan.phases[0].duration == nil)
    #expect(plan.phases[2].duration == 30)
    #expect(WorkoutPlan(name: "Vide", rounds: 3, steps: []).phases.isEmpty)
}

@Test(arguments: [(10, 3, 11), (10, 2, 12), (10, 4, 10), (9, 3, 10), (5, 3, 9), (9, 5, 9), (10, 5, 10)])
func progression(done: Int, feeling: Int, expected: Int) {
    let adjusted = ProgressionEngine.adjust(plan: plan, after: result(done: done, feeling: feeling), lastIncrease: [:])
    #expect(adjusted.plan.steps[0].target == expected)
    #expect(adjusted.plan.steps[1].target == 30)
    #expect(adjusted.adjustments.count == (expected == 10 ? 0 : 1))
}

@Test func onlyOneIncreasePerWeek() {
    let good = result(done: 10, feeling: 3)
    #expect(ProgressionEngine.adjust(plan: plan, after: good, lastIncrease: ["squat": now.addingTimeInterval(-6 * 86_400)]).adjustments.isEmpty)
    #expect(ProgressionEngine.adjust(plan: plan, after: good, lastIncrease: ["squat": now.addingTimeInterval(-7 * 86_400)]).adjustments.count == 1)
}

@Test func editedPlanIsLeftAlone() {
    #expect(ProgressionEngine.adjust(plan: plan, after: result(done: 8, feeling: 2, target: 8), lastIncrease: [:]).adjustments.isEmpty)
}

@Test func defaultPlansUseKnownExercises() {
    #expect(DefaultPlans.all.flatMap(\.steps).allSatisfy { $0.exercise != nil })
    #expect(Set(DefaultPlans.all.flatMap(\.steps).map(\.id)).count == DefaultPlans.all.flatMap(\.steps).count)
}
