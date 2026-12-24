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
            metrics.deepHours = sleep * (0.15 + noise(0.03))
            metrics.remHours = sleep * (0.22 + noise(0.04))
            metrics.coreHours = sleep - metrics.deepHours! - metrics.remHours!
            metrics.awakeHours = 0.3 + noise(0.2)
            // VFC et humeur suivent en partie le sommeil : les corrélations ont de quoi s'afficher.
            metrics.hrv = 48 + trend * 6 + (sleep - 7.3) * 4 + noise(5)
            metrics.restingHR = 62 - trend * 3 - (sleep - 7.3) + noise(1.5)
            metrics.mood = (0.15 + (sleep - 7.3) * 0.25 + noise(0.3)).clamped(-1...1)
            let isGood = metrics.mood! > 0.1
            metrics.moodLabels = isGood ? [["Calme", "Content", "Fier"][index % 3]] : [["Stressé", "Vidé", "Inquiet"][index % 3]]
            metrics.moodCauses = isGood ? [["Sport", "Amis", "Famille"][index % 3]] : [["Travail", "Tâches"][index % 2]]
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
            metrics.steps = (6500 + trend * 1800 + noise(2500)).rounded()
            if index % 9 == 0 { metrics.vo2Max = 38 + trend * 4 + noise(0.5) }
            if index % 7 == 0 { metrics.weightKg = 78 - trend * 2 + noise(0.4) }
            return metrics
        }
    }

    /// Réponses fictives à « ta forme réelle », surtout liées à l'humeur : le réglage du score a de quoi s'afficher.
    public static func checkIns(for scores: [DayScore]) -> [Date: Int] {
        Dictionary(uniqueKeysWithValues: scores.dropLast().suffix(45).compactMap { score in
            guard let sleep = score.subscores[.sleep], let mind = score.subscores[.mind] else { return nil }
            return (score.day, Int(((sleep * 0.1 + mind * 0.9) / 20).rounded()).clamped(1...5))
        })
    }

    /// Nuit fictive cohérente avec les totaux du jour.
    public static func sleepSegments(for metrics: DayMetrics) -> [SleepSegment] {
        guard let bedtime = metrics.bedtimeMinutes, let deep = metrics.deepHours, let rem = metrics.remHours, let core = metrics.coreHours else { return [] }
        var cursor = metrics.day.addingTimeInterval(bedtime * 60)
        var result: [SleepSegment] = []
        // Plus de sommeil profond en début de nuit, plus de paradoxal en fin de nuit.
        for (deepShare, remShare) in [(0.45, 0.08), (0.3, 0.2), (0.2, 0.3), (0.05, 0.42)] {
            for (stage, hours) in [(SleepStage.core, core / 8), (.deep, deep * deepShare), (.core, core / 8), (.rem, rem * remShare),
                                   (.awake, (metrics.awakeHours ?? 0) / 4)] where hours > 0 {
                let interval = DateInterval(start: cursor, duration: hours * 3600)
                result.append(SleepSegment(stage: stage, interval: interval))
                cursor = interval.end
            }
        }
        return result
    }

    public static func sessions(for history: [DayMetrics]) -> [SportSession] {
        let kinds = [("Renforcement", "figure.strengthtraining.functional"), ("Badminton", "figure.badminton"), ("Vélo", "figure.outdoor.cycle")]
        return history.filter { $0.workoutCount > 0 }.enumerated().map { index, day in
            SportSession(id: UUID(), date: day.day.addingTimeInterval(18.5 * 3600), minutes: day.workoutMinutes,
                         name: kinds[index % 3].0, symbol: kinds[index % 3].1, calories: day.workoutMinutes * 7)
        }.reversed()
    }
}
