#if canImport(HealthKit) && !os(macOS)
import Foundation
import HealthKit

/// Accès à Santé. Santé ne dit jamais si une lecture a été refusée : elle renvoie juste « rien ».
public final class HealthKitService: Sendable {
    public static let shared = HealthKitService()

    public let store = HKHealthStore()

    public static let readTypes: Set<HKObjectType> = [
        HKCategoryType(.sleepAnalysis), HKCategoryType(.mindfulSession),
        HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.restingHeartRate), HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned), HKQuantityType(.appleExerciseTime), HKQuantityType(.dietaryWater),
        HKQuantityType(.workoutEffortScore), HKQuantityType(.estimatedWorkoutEffortScore),
        HKObjectType.stateOfMindType(), HKObjectType.workoutType()
    ]

    /// Types dont l'arrivée recalcule le score en arrière-plan.
    public static let observedTypes: [HKSampleType] = [
        HKCategoryType(.sleepAnalysis), HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.restingHeartRate),
        HKQuantityType(.dietaryWater), HKObjectType.stateOfMindType(), HKObjectType.workoutType()
    ]

    public var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// iPhone : n'écrit que l'eau. La montre écrit aussi les séances.
    public func requestAuthorization(includeWorkouts: Bool) async throws {
        guard isAvailable else { return }
        var share: Set<HKSampleType> = [HKQuantityType(.dietaryWater)]
        if includeWorkouts {
            share.formUnion([HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)])
        }
        try await store.requestAuthorization(toShare: share, read: Self.readTypes)
    }

    // MARK: Eau

    public func addWater(liters: Double, date: Date = .now) async throws {
        let quantity = HKQuantity(unit: .liter(), doubleValue: liters)
        try await store.save(HKQuantitySample(type: HKQuantityType(.dietaryWater), quantity: quantity, start: date, end: date))
    }

    public func waterToday() async throws -> Double {
        let today = Calendar.betterLife.startOfDay(for: .now)
        return try await daily(.dietaryWater, unit: .liter(), options: .cumulativeSum, from: today)[today] ?? 0
    }

    public func waterByDay(since start: Date) async throws -> [Date: Double] {
        try await daily(.dietaryWater, unit: .liter(), options: .cumulativeSum, from: start)
    }

    // MARK: Historique

    /// - `feelings` : ressenti (1 à 5) des séances BetterLife, par identifiant HealthKit.
    public func history(days: Int, feelings: [UUID: Int] = [:], now: Date = .now) async throws -> [DayMetrics] {
        let calendar = Calendar.betterLife
        let start = calendar.day(1 - days, from: now)
        let bpm = HKUnit.count().unitDivided(by: .minute())

        async let sleepSamples = categorySamples(.sleepAnalysis, from: calendar.day(-1, from: start))
        async let mindfulSamples = categorySamples(.mindfulSession, from: start)
        async let hrvSamples = quantitySamples(.heartRateVariabilitySDNN, from: calendar.day(-1, from: start))
        async let moods = stateOfMind(from: calendar.day(-1, from: start))
        async let workouts = workouts(since: start)
        async let efforts = effortSamples(from: start)
        async let resting = daily(.restingHeartRate, unit: bpm, options: .discreteAverage, from: start)
        async let energy = daily(.activeEnergyBurned, unit: .kilocalorie(), options: .cumulativeSum, from: start)
        async let exercise = daily(.appleExerciseTime, unit: .minute(), options: .cumulativeSum, from: start)
        async let water = waterByDay(since: start)

        let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
        let nights = SleepAnalyzer.nights(try await sleepSamples.filter { asleep.contains($0.value) }
            .map { DateInterval(start: $0.startDate, end: $0.endDate) })
        let hrv = try await hrvSamples.map { ($0.startDate, $0.quantity.doubleValue(for: .secondUnit(with: .milli))) }
        let moodPoints = try await moods.map { ($0.endDate, $0.valence) }
        let workoutsByDay = Dictionary(grouping: try await workouts) { calendar.startOfDay(for: $0.startDate) }
        let mindfulByDay = Dictionary(grouping: try await mindfulSamples) { calendar.startOfDay(for: $0.startDate) }
        let effortList = try await efforts
        let (restingByDay, energyByDay, exerciseByDay, waterByDay) = try await (resting, energy, exercise, water)

        // Index par jour : évite de reparcourir tous les échantillons pour chaque jour.
        let hrvByDay = Dictionary(grouping: hrv) { calendar.startOfDay(for: $0.0) }
        let moodByDay = Dictionary(grouping: moodPoints) { calendar.startOfDay(for: $0.0) }

        return (0..<days).map { offset in
            let day = calendar.day(offset, from: start)
            let isToday = offset == days - 1
            var metrics = DayMetrics(day: day)

            let nearbyHRV = (hrvByDay[calendar.day(-1, from: day)] ?? []) + (hrvByDay[day] ?? [])
            if let night = nights[day] {
                metrics.sleepHours = night.hours
                metrics.bedtimeMinutes = night.main.start.timeIntervalSince(day) / 60
                metrics.wakeMinutes = night.main.end.timeIntervalSince(day) / 60
                metrics.hrv = nearbyHRV.filter { night.main.contains($0.0) }.map(\.1).mean
            }
            if metrics.hrv == nil {
                // Montre non portée la nuit : on prend les mesures d'avant 10 h.
                let limit = day.addingTimeInterval(10 * 3600)
                metrics.hrv = nearbyHRV.filter { $0.0 >= day && $0.0 < limit }.map(\.1).mean
            }
            metrics.restingHR = restingByDay[day]

            if isToday {
                // Score du jour : humeur des dernières 24 h.
                let limit = now.addingTimeInterval(-86_400)
                metrics.mood = moodPoints.filter { $0.0 >= limit && $0.0 <= now }.map(\.1).mean
            } else {
                metrics.mood = moodByDay[day]?.map(\.1).mean
            }

            for workout in workoutsByDay[day] ?? [] {
                let minutes = workout.duration / 60
                metrics.workoutCount += 1
                metrics.workoutMinutes += minutes
                metrics.trainingLoad += minutes * effort(of: workout, samples: effortList, feelings: feelings)
            }
            metrics.activeEnergy = energyByDay[day]
            metrics.exerciseMinutes = exerciseByDay[day]
            metrics.waterLiters = waterByDay[day]
            metrics.mindfulMinutes = mindfulByDay[day].map { $0.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 60 }
            return metrics
        }
    }

    public func workouts(since start: Date) async throws -> [HKWorkout] {
        try await HKSampleQueryDescriptor(predicates: [.workout(predicate(from: start))], sortDescriptors: [SortDescriptor(\.startDate)])
            .result(for: store)
    }

    /// Effort de 1 à 10 : ressenti BetterLife, sinon note Apple, sinon 5.
    private func effort(of workout: HKWorkout, samples: [HKQuantitySample], feelings: [UUID: Int]) -> Double {
        if let feeling = feelings[workout.uuid] { return Double(feeling * 2) }
        let related = samples.filter { $0.startDate < workout.endDate && $0.endDate > workout.startDate }
        let manual = related.first { $0.quantityType == HKQuantityType(.workoutEffortScore) }
        return (manual ?? related.first)?.quantity.doubleValue(for: .appleEffortScore()) ?? 5
    }

    // MARK: Arrière-plan

    /// Prévient quand Santé reçoit de nouvelles données, même app fermée (iOS).
    public func observeChanges(_ onChange: @escaping @Sendable () async -> Void) {
        guard isAvailable else { return }
        for type in Self.observedTypes {
            let query = HKObserverQuery(sampleType: type, predicate: nil) { _, completion, error in
                // `completion` doit toujours être appelé, sinon iOS cesse de réveiller l'app.
                let done = UncheckedCompletion(call: completion)
                guard error == nil else { return done.call() }
                Task {
                    await onChange()
                    done.call()
                }
            }
            store.execute(query)
            #if os(iOS)
            store.enableBackgroundDelivery(for: type, frequency: .hourly) { _, _ in }
            #endif
        }
    }

    private struct UncheckedCompletion: @unchecked Sendable { let call: HKObserverQueryCompletionHandler }

    // MARK: Requêtes

    private func predicate(from start: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: start, end: nil)
    }

    private func categorySamples(_ id: HKCategoryTypeIdentifier, from start: Date) async throws -> [HKCategorySample] {
        try await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(id), predicate: predicate(from: start))],
                                          sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store)
    }

    private func quantitySamples(_ id: HKQuantityTypeIdentifier, from start: Date) async throws -> [HKQuantitySample] {
        try await HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id), predicate: predicate(from: start))],
                                          sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store)
    }

    private func effortSamples(from start: Date) async throws -> [HKQuantitySample] {
        async let manual = quantitySamples(.workoutEffortScore, from: start)
        async let estimated = quantitySamples(.estimatedWorkoutEffortScore, from: start)
        return try await manual + estimated
    }

    private func stateOfMind(from start: Date) async throws -> [HKStateOfMind] {
        try await HKSampleQueryDescriptor(predicates: [.stateOfMind(predicate(from: start))], sortDescriptors: [SortDescriptor(\.startDate)])
            .result(for: store)
    }

    /// Agrégat par jour (somme ou moyenne), dédoublonné par Santé entre iPhone et montre.
    private func daily(_ id: HKQuantityTypeIdentifier, unit: HKUnit, options: HKStatisticsOptions, from start: Date) async throws -> [Date: Double] {
        let calendar = Calendar.betterLife
        let anchor = calendar.startOfDay(for: start)
        let collection = try await HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate(from: anchor)),
            options: options, anchorDate: anchor, intervalComponents: DateComponents(day: 1)).result(for: store)
        var result: [Date: Double] = [:]
        collection.enumerateStatistics(from: anchor, to: .now) { statistics, _ in
            let quantity = options.contains(.cumulativeSum) ? statistics.sumQuantity() : statistics.averageQuantity()
            if let quantity { result[calendar.startOfDay(for: statistics.startDate)] = quantity.doubleValue(for: unit) }
        }
        return result
    }
}
#endif
