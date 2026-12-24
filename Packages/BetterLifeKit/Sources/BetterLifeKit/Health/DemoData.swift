import Foundation

/// 60 jours de données fictives, identiques à chaque lancement. Toujours étiquetées « DÉMO » à l'écran.
public enum DemoData {
    private struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { // SplitMix64
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    public static func history(days: Int = 60, now: Date = .now, calendar: Calendar = .betterLife) -> [DayMetrics] {
        var random = Generator(state: 2027)
        func noise(_ amplitude: Double) -> Double { Double.random(in: -amplitude...amplitude, using: &random) }

        return (0..<days).map { index in
            let day = calendar.day(index - days + 1, from: now)
            let weekday = calendar.component(.weekday, from: day)
            let trend = Double(index) / Double(days) // légère amélioration au fil du temps
            var metrics = DayMetrics(day: day)
            let sleep = 7.1 + trend * 0.5 + noise(1.1)
            metrics.sleepHours = sleep
            metrics.bedtimeMinutes = -45 + noise(40)
            metrics.wakeMinutes = metrics.bedtimeMinutes! + sleep * 60 + 20
            // VFC et humeur suivent en partie le sommeil : les corrélations ont de quoi s'afficher.
            metrics.hrv = 48 + trend * 6 + (sleep - 7.3) * 4 + noise(5)
            metrics.restingHR = 62 - trend * 3 - (sleep - 7.3) + noise(1.5)
            metrics.mood = (0.15 + (sleep - 7.3) * 0.25 + noise(0.3)).clamped(-1...1)
            let trains = [3, 5, 7].contains(weekday)
            if trains {
                metrics.workoutCount = 1
                metrics.workoutMinutes = 28 + trend * 10 + noise(5)
                metrics.trainingLoad = metrics.workoutMinutes * 5
            }
            metrics.activeEnergy = 380 + metrics.workoutMinutes * 7 + noise(80)
            metrics.exerciseMinutes = 15 + metrics.workoutMinutes + noise(8)
            metrics.waterLiters = ((1.8 + noise(0.7)) * 4).rounded() / 4
            metrics.mindfulMinutes = index % 3 == 0 ? 10 : nil
            metrics.habitCompletion = noise(1) > -0.4 ? 1 : 0.5
            return metrics
        }
    }
}
