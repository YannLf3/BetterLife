import Foundation

/// Calcule les prochaines heures de rappel d'eau.
/// Une notification locale ne peut pas vérifier l'objectif au moment de sonner :
/// on programme donc des dates précises, recalculées à chaque mise à jour des données.
public enum ReminderPlanner {
    public static func waterDates(settings: ReminderSettings, goalReachedToday: Bool, now: Date,
                                  maxCount: Int = 40, calendar: Calendar = .betterLife) -> [Date] {
        guard settings.waterEnabled, settings.waterIntervalHours > 0, settings.waterStartHour <= settings.waterEndHour else { return [] }
        var dates: [Date] = []
        for offset in (goalReachedToday ? 1 : 0)..<7 {
            let day = calendar.day(offset, from: now)
            for hour in stride(from: settings.waterStartHour, through: settings.waterEndHour, by: settings.waterIntervalHours) {
                guard let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), date > now else { continue }
                dates.append(date)
                if dates.count == maxCount { return dates }
            }
        }
        return dates
    }
}
