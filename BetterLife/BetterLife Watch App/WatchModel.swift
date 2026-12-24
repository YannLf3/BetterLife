import BetterLifeKit
import Foundation
import Observation
import WatchConnectivity
import WatchKit
import WidgetKit

/// État de l'app montre : dernière version reçue de l'iPhone, et envoi des événements.
@Observable
final class WatchModel: NSObject, WCSessionDelegate {
    static let shared = WatchModel()

    private(set) var payload: WatchPayload
    private(set) var waterToday = 0.0
    var errorMessage: String?

    @ObservationIgnored private var connectivityTasks: [WKWatchConnectivityRefreshBackgroundTask] = []
    @ObservationIgnored private let isUITest = ProcessInfo.processInfo.arguments.contains("-uiTest")

    private override init() {
        payload = SharedStore.load(WatchPayload.self, from: .watchPayload) ?? .initial
        super.init()
        if isUITest {
            payload = .initial
            payload.isDemo = true
            payload.snapshot = .placeholder
            payload.snapshot?.isDemo = true
            payload.suggestedPlan = DefaultPlans.all[0]
            payload.coachTitle = "C'est le bon jour"
            payload.habits = [.init(id: UUID(), name: "Lecture", symbol: "book.fill", isBoolean: false, goal: 20, unit: "min", value: 5),
                              .init(id: UUID(), name: "Marche", symbol: "figure.walk", isBoolean: true, goal: 1, unit: "", value: 1)]
            waterToday = 1.25
        }
        payload.resetIfNewDay()
    }

    func activate() {
        WorkoutManager.shared.isDemo = { WatchModel.shared.payload.isDemo }
        WorkoutManager.shared.onFinish = { WatchModel.shared.send(.workout($0)) }
        guard WCSession.isSupported(), !isUITest else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func becameActive() async {
        await WorkoutManager.shared.recover()
        payload.resetIfNewDay()
        guard !isUITest else { return }
        // Sans effet visible si tout a déjà été demandé.
        try? await HealthKitService.shared.requestAuthorization()
        await refreshWater()
    }

    // MARK: Actions

    func addWater(_ liters: Double) async {
        guard !payload.isDemo else { waterToday += liters; return }
        do {
            try await HealthKitService.shared.addWater(liters: liters)
            WKInterfaceDevice.current().play(.success)
            await refreshWater()
        } catch {
            errorMessage = "Eau non enregistrée. Autorise BetterLife à écrire dans Santé."
        }
    }

    func saveMood(_ valence: Double) async {
        guard !payload.isDemo else { return }
        do {
            try await HealthKitService.shared.saveMood(MoodEntry(valence: valence, labels: [], causes: []))
            Haptics.play(.success)
        } catch { errorMessage = "Humeur non enregistrée. Autorise BetterLife à écrire dans Santé." }
    }

    func saveBreathing(start: Date, end: Date) async {
        guard !payload.isDemo, end.timeIntervalSince(start) >= 30 else { return }
        do {
            try await HealthKitService.shared.saveMindfulSession(start: start, end: end)
            Haptics.play(.success)
        } catch { errorMessage = "Respiration non enregistrée. Autorise BetterLife à écrire dans Santé." }
    }

    private func refreshWater() async {
        guard !payload.isDemo else { return }
        if let water = try? await HealthKitService.shared.waterToday() { waterToday = water }
    }

    func setHabit(_ id: UUID, value: Double) {
        payload.resetIfNewDay()
        guard let index = payload.habits.firstIndex(where: { $0.id == id }) else { return }
        payload.habits[index].value = max(0, value)
        savePayload()
        send(.habit(id: id, day: payload.day, value: max(0, value)))
        WKInterfaceDevice.current().play(.click)
    }

    func saveCheckIn(_ value: Int) {
        payload.resetIfNewDay()
        payload.checkIn = value
        savePayload()
        if !payload.isDemo { send(.checkIn(day: payload.day, value: value)) }
        WKInterfaceDevice.current().play(.success)
    }

    func addNote(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        send(.journal(id: UUID(), date: .now, text: text))
        WKInterfaceDevice.current().play(.success)
    }

    func send(_ event: WatchEvent) {
        guard !isUITest else { return }
        do {
            // File d'attente gérée par le système : livré même si l'iPhone est loin.
            WCSession.default.transferUserInfo(["event": try JSONEncoder().encode(event)])
        } catch { errorMessage = "Envoi à l'iPhone impossible." }
    }

    // MARK: Réception

    private func receive(_ data: Data?) {
        if let data, let new = try? JSONDecoder().decode(WatchPayload.self, from: data) {
            payload = new
            payload.resetIfNewDay()
            savePayload()
            if let snapshot = new.snapshot {
                try? SharedStore.save(snapshot, to: .snapshot)
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        completeTasksIfPossible()
    }

    private func savePayload() {
        guard !isUITest else { return }
        try? SharedStore.save(payload, to: .watchPayload)
    }

    func keep(_ task: WKWatchConnectivityRefreshBackgroundTask) {
        connectivityTasks.append(task)
        completeTasksIfPossible()
    }

    private func completeTasksIfPossible() {
        guard WCSession.default.activationState == .activated, !WCSession.default.hasContentPending else { return }
        connectivityTasks.forEach { $0.setTaskCompletedWithSnapshot(false) }
        connectivityTasks = []
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        let data = session.receivedApplicationContext["payload"] as? Data
        Task { @MainActor in self.receive(data) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        let data = context["payload"] as? Data
        Task { @MainActor in self.receive(data) }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let data = userInfo["payload"] as? Data
        Task { @MainActor in self.receive(data) }
    }
}
