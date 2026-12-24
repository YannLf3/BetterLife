import BetterLifeKit
import Foundation
import UserNotifications

enum NotificationScheduler {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Reprogramme tous les rappels de l'app.
    static func reschedule(settings: ReminderSettings, waterGoalReached: Bool, workouts: [(Date, String)]) async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        center.removeAllPendingNotificationRequests()

        let calendar = Calendar.betterLife
        for date in ReminderPlanner.waterDates(settings: settings, goalReachedToday: waterGoalReached, now: .now) {
            await add("water-\(Int(date.timeIntervalSince1970))", title: "Un verre d'eau ?", body: "Pense à t'hydrater.",
                      at: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date), repeats: false)
        }
        if settings.bedtimeEnabled {
            await add("bedtime", title: "Pose les écrans", body: "Coucher dans 30 min.", at: time(settings.bedtimeMinutes), repeats: true)
        }
        if settings.moodEnabled {
            await add("mood", title: "Comment s'est passée ta journée ?", body: "Prends dix secondes pour noter ton humeur et ta forme réelle.",
                      at: time(settings.moodMinutes), repeats: true)
        }
        if settings.workoutEnabled {
            for (day, name) in workouts {
                guard let date = calendar.date(bySettingHour: settings.workoutMinutes / 60, minute: settings.workoutMinutes % 60, second: 0, of: day), date > .now else { continue }
                await add("workout-\(Int(day.timeIntervalSince1970))", title: name, body: "Ta séance est prévue aujourd'hui.",
                          at: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date), repeats: false)
            }
        }
        if settings.weeklyReportEnabled {
            await add("weekly-report", title: "Ton bilan de la semaine est prêt", body: "Ouvre BetterLife pour le lire.",
                      at: DateComponents(hour: 8, minute: 0, weekday: 2), repeats: true)
        }
    }

    private static func time(_ minutes: Int) -> DateComponents { DateComponents(hour: minutes / 60, minute: minutes % 60) }

    private static func add(_ id: String, title: String, body: String, at components: DateComponents, repeats: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
