import BetterLifeKit
import SwiftUI
import WatchKit

@main
struct BetterLifeWatchApp: App {
    @WKApplicationDelegateAdaptor private var delegate: AppDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(WatchModel.shared)
                .environment(WorkoutManager.shared)
                .environment(\.locale, .french)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await WatchModel.shared.becameActive() } }
        }
    }
}

final class AppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() { WatchModel.shared.activate() }

    /// watchOS réveille l'app quand l'iPhone envoie un score : la complication se met à jour.
    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            if let task = task as? WKWatchConnectivityRefreshBackgroundTask {
                WatchModel.shared.keep(task)
            } else {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }
}
