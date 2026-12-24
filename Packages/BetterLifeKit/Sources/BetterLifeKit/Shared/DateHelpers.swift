import Foundation

public extension Calendar {
    /// Calendrier de l'app : semaines du lundi au dimanche, textes en français.
    static var betterLife: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "fr_FR")
        calendar.timeZone = .current
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func day(_ offset: Int, from date: Date) -> Date {
        startOfDay(for: self.date(byAdding: .day, value: offset, to: startOfDay(for: date)) ?? date)
    }

    func startOfWeek(for date: Date) -> Date {
        dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(for: date)
    }

    func daysBetween(_ start: Date, _ end: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: start), to: startOfDay(for: end)).day ?? 0
    }
}

public extension Locale {
    static let french = Locale(identifier: "fr_FR")
}

public extension Double {
    /// « 7,5 » : nombre au format français.
    func french(_ digits: Int = 0) -> String {
        formatted(.number.precision(.fractionLength(0...digits)).locale(.french))
    }

    /// « 7 h 30 » à partir d'heures décimales.
    var hoursText: String {
        let minutes = Int((self * 60).rounded())
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(String(format: "%02d", minutes % 60))"
    }
}

public extension Collection where Element == Double {
    var mean: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }

    var standardDeviation: Double? {
        guard count > 1, let mean else { return nil }
        return (reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(count - 1)).squareRoot()
    }
}

public extension Comparable {
    func clamped(_ range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
