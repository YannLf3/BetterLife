import BetterLifeKit
import Foundation
import SwiftData
import Testing
@testable import BetterLife

@MainActor
struct BetterLifeTests {
    /// La montre peut livrer deux fois le même message : la progression ne s'applique qu'une fois.
    @Test func workoutFromWatchIsRecordedOnce() throws {
        let model = AppModel(inMemory: true)
        model.seedDefaults()
        let plan = DefaultPlans.all[0]
        let step = plan.steps[0]
        let result = WorkoutResult(date: .now, planID: plan.id, planName: plan.name, durationSeconds: 600, steps: [
            StepResult(stepID: step.id, exerciseID: step.exerciseID, round: 1, target: step.target, done: step.target)
        ], feeling: 3, healthKitID: nil)

        model.handle(.workout(result))
        model.handle(.workout(result))

        #expect(try model.context.fetchCount(FetchDescriptor<WorkoutLog>()) == 1)
        #expect(try model.context.fetchCount(FetchDescriptor<ProgressionEntry>()) == 1)
        let id = plan.id
        let template = try #require(try model.context.fetch(FetchDescriptor<WorkoutTemplate>(predicate: #Predicate { $0.id == id })).first)
        #expect(template.plan.steps[0].target == step.target + 1)
        #expect(template.plan.steps[1].target == plan.steps[1].target)
    }

    @Test func habitValueIsReplacedNotAdded() throws {
        let model = AppModel(inMemory: true)
        let id = UUID()
        let day = Calendar.betterLife.startOfDay(for: .now)
        model.handle(.habit(id: id, day: day, value: 5))
        model.handle(.habit(id: id, day: day, value: 10))
        #expect(try model.habitValue(id, day: day) == 10)
        #expect(try model.context.fetchCount(FetchDescriptor<HabitLog>()) == 1)
    }

    @Test func exportCanBeImportedBack() async throws {
        let model = AppModel(inMemory: true)
        model.seedDefaults()
        await model.refresh()
        let files = try model.exportFiles()
        #expect(files.map(\.pathExtension) == ["json", "csv"])
        let other = AppModel(inMemory: true)
        try other.importBackup(from: files[0])
        #expect(try other.context.fetchCount(FetchDescriptor<WorkoutTemplate>()) == DefaultPlans.all.count)
    }

    @Test func checkInFromWatchReplacesPreviousAnswer() async throws {
        let model = AppModel(inMemory: true)
        await model.refresh()
        model.settings.demoMode = false
        let day = Calendar.betterLife.startOfDay(for: .now)
        model.handle(.checkIn(day: day, value: 2))
        model.handle(.checkIn(day: day, value: 5))
        #expect(try model.context.fetch(FetchDescriptor<CheckIn>()).map(\.value) == [5])
    }

    @Test func newProgramAddsItsPlansOnceAndArchivesTheOldOne() throws {
        let model = AppModel(inMemory: true)
        model.seedDefaults()
        let old = Calendar.betterLife.day(-56, from: Calendar.betterLife.startOfWeek(for: .now))
        model.startProgram(.restart, on: old)
        model.startProgram(.strength, on: .now)
        model.startProgram(.strength, on: .now)
        #expect(model.settings.pastPrograms.map(\.goal) == [.restart])
        let ids = try model.context.fetch(FetchDescriptor<WorkoutTemplate>()).map(\.id)
        #expect(ids.count == DefaultPlans.all.count + 2)
        #expect(Set(ids).count == ids.count)
    }

    @Test func backupFolderIsRememberedAndWritten() async throws {
        let suite = "backup-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let model = AppModel(inMemory: true)
        model.seedDefaults()
        let data = try Backup(context: model.context, settings: model.settings, metrics: []).withoutHealthData().encoded()

        try BackupFolder(defaults: defaults).choose(url)
        let folder = BackupFolder(defaults: defaults) // comme après un redémarrage
        #expect(folder.isEnabled)
        await folder.write(data)
        #expect(folder.lastError == nil)
        #expect(folder.lastDate != nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: url.path).count == 1)

        try FileManager.default.removeItem(at: url)
        await folder.write(data)
        #expect(folder.lastError != nil)
    }
}
