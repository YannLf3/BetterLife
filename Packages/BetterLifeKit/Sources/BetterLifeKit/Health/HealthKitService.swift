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
        HKQuantityType(.vo2Max), HKQuantityType(.bodyMass), HKQuantityType(.stepCount),
        HKObjectType.stateOfMindType(), HKObjectType.workoutType()
    ]

    /// Types dont l'arrivée recalcule le score en arrière-plan.
    public static let observedTypes: [HKSampleType] = [
        HKCategoryType(.sleepAnalysis), HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.restingHeartRate),
        HKQuantityType(.dietaryWater), HKObjectType.stateOfMindType(), HKObjectType.workoutType()
    ]

    public var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        let share: Set<HKSampleType> = [
            HKQuantityType(.dietaryWater), HKObjectType.stateOfMindType(), HKCategoryType(.mindfulSession),
            HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)
        ]
        try await store.requestAuthorization(toShare: share, read: Self.readTypes)
    }

    // MARK: Eau

    /// `id` : Santé remplace au lieu d'ajouter si le même verre est enregistré deux fois.
    public func addWater(liters: Double, date: Date = .now, id: UUID = UUID()) async throws {
        let quantity = HKQuantity(unit: .liter(), doubleValue: liters)
        try await store.save(HKQuantitySample(type: HKQuantityType(.dietaryWater), quantity: quantity, start: date, end: date, metadata: [
            HKMetadataKeySyncIdentifier: id.uuidString, HKMetadataKeySyncVersion: 1
        ]))
    }

    public func waterToday() async throws -> Double {
        let today = Calendar.betterLife.startOfDay(for: .now)
        return try await daily(.dietaryWater, unit: .liter(), options: .cumulativeSum, from: today)[today] ?? 0
    }

    public func waterByDay(since start: Date) async throws -> [Date: Double] {
        try await daily(.dietaryWater, unit: .liter(), options: .cumulativeSum, from: start)
    }

    // MARK: Mental

    public func saveMood(_ entry: MoodEntry) async throws {
        try await store.save(HKStateOfMind(date: entry.date, kind: .momentaryEmotion, valence: entry.valence.clamped(-1...1),
                                           labels: entry.labels.compactMap { name in HKStateOfMind.Label.french.first { $0.1 == name }?.0 },
                                           associations: entry.causes.compactMap { name in HKStateOfMind.Association.french.first { $0.1 == name }?.0 }))
    }

    public func saveMindfulSession(start: Date, end: Date) async throws {
        try await store.save(HKCategorySample(type: HKCategoryType(.mindfulSession), value: HKCategoryValue.notApplicable.rawValue, start: start, end: end))
    }

    // MARK: Sommeil

    /// Phases d'une nuit, pour le jour du réveil.
    public func sleepSegments(for day: Date) async throws -> [SleepSegment] {
        let calendar = Calendar.betterLife
        let samples = try await categorySamples(.sleepAnalysis, from: calendar.day(-1, from: day).addingTimeInterval(18 * 3600),
                                                to: calendar.startOfDay(for: day).addingTimeInterval(18 * 3600))
        return samples.compactMap(Self.segment)
    }

    private static func segment(_ sample: HKCategorySample) -> SleepSegment? {
        let stage: SleepStage
        switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
        case .awake: stage = .awake
        case .asleepREM: stage = .rem
        case .asleepCore: stage = .core
        case .asleepDeep: stage = .deep
        default: return nil
        }
        return SleepSegment(stage: stage, interval: DateInterval(start: sample.startDate, end: sample.endDate))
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
        async let vo2 = daily(.vo2Max, unit: HKUnit(from: "ml/kg*min"), options: .discreteAverage, from: start)
        async let weight = daily(.bodyMass, unit: .gramUnit(with: .kilo), options: .discreteAverage, from: start)
        async let steps = daily(.stepCount, unit: .count(), options: .cumulativeSum, from: start)

        let asleep = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
        let sleep = try await sleepSamples
        let segments = Dictionary(grouping: sleep.compactMap(Self.segment)) { calendar.startOfDay(for: $0.interval.start) }
        let nights = SleepAnalyzer.nights(sleep.filter { asleep.contains($0.value) }
            .map { DateInterval(start: $0.startDate, end: $0.endDate) })
        let hrv = try await hrvSamples.map { ($0.startDate, $0.quantity.doubleValue(for: .secondUnit(with: .milli))) }
        let moodSamples = try await moods
        let moodPoints = moodSamples.map { ($0.endDate, $0.valence) }
        let moodSamplesByDay = Dictionary(grouping: moodSamples) { calendar.startOfDay(for: $0.endDate) }
        let workoutsByDay = Dictionary(grouping: try await workouts) { calendar.startOfDay(for: $0.startDate) }
        let mindfulByDay = Dictionary(grouping: try await mindfulSamples) { calendar.startOfDay(for: $0.startDate) }
        let effortList = try await efforts
        let (restingByDay, energyByDay, exerciseByDay, waterByDay) = try await (resting, energy, exercise, water)
        let (vo2ByDay, weightByDay, stepsByDay) = try await (vo2, weight, steps)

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
            if let night = nights[day] {
                let nearby = (segments[calendar.day(-1, from: day)] ?? []) + (segments[day] ?? [])
                let stages = SleepAnalyzer.stageHours(nearby, during: night.main)
                metrics.deepHours = stages[.deep]
                metrics.remHours = stages[.rem]
                metrics.coreHours = stages[.core]
                metrics.awakeHours = stages[.awake]
            }
            if let entries = moodSamplesByDay[day] {
                metrics.moodLabels = entries.flatMap(\.labels).compactMap { label in HKStateOfMind.Label.french.first { $0.0 == label }?.1 }
                metrics.moodCauses = entries.flatMap(\.associations).compactMap { cause in HKStateOfMind.Association.french.first { $0.0 == cause }?.1 }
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
            metrics.vo2Max = vo2ByDay[day]
            metrics.weightKg = weightByDay[day]
            metrics.steps = stepsByDay[day]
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

    private func predicate(from start: Date, to end: Date? = nil) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: start, end: end)
    }

    private func categorySamples(_ id: HKCategoryTypeIdentifier, from start: Date, to end: Date? = nil) async throws -> [HKCategorySample] {
        try await HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(id), predicate: predicate(from: start, to: end))],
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

extension HKStateOfMind.Label {
    /// Même ordre et mêmes textes que `MoodEntry.allLabels`.
    static let french: [(HKStateOfMind.Label, String)] = [
        (.amazed, "Émerveillé"), (.amused, "Amusé"), (.angry, "En colère"), (.anxious, "Anxieux"), (.ashamed, "Honteux"), (.brave, "Courageux"),
        (.calm, "Calme"), (.content, "Content"), (.disappointed, "Déçu"), (.discouraged, "Découragé"), (.disgusted, "Dégoûté"),
        (.embarrassed, "Gêné"), (.excited, "Enthousiaste"), (.frustrated, "Frustré"), (.grateful, "Reconnaissant"), (.guilty, "Coupable"),
        (.happy, "Heureux"), (.hopeless, "Désespéré"), (.irritated, "Irrité"), (.jealous, "Jaloux"), (.joyful, "Joyeux"), (.lonely, "Seul"),
        (.passionate, "Passionné"), (.peaceful, "Apaisé"), (.proud, "Fier"), (.relieved, "Soulagé"), (.sad, "Triste"), (.scared, "Effrayé"),
        (.stressed, "Stressé"), (.surprised, "Surpris"), (.worried, "Inquiet"), (.annoyed, "Agacé"), (.confident, "Confiant"),
        (.drained, "Vidé"), (.hopeful, "Plein d'espoir"), (.indifferent, "Indifférent"), (.overwhelmed, "Débordé"), (.satisfied, "Satisfait")
    ]
}

extension HKStateOfMind.Association {
    static let french: [(HKStateOfMind.Association, String)] = [
        (.community, "Communauté"), (.currentEvents, "Actualité"), (.dating, "Rencontres"), (.education, "Études"), (.family, "Famille"),
        (.fitness, "Sport"), (.friends, "Amis"), (.health, "Santé"), (.hobbies, "Loisirs"), (.identity, "Identité"), (.money, "Argent"),
        (.partner, "Couple"), (.selfCare, "Temps pour soi"), (.spirituality, "Spiritualité"), (.tasks, "Tâches"), (.travel, "Voyage"),
        (.work, "Travail"), (.weather, "Météo")
    ]
}

public extension SportSession {
    init(_ workout: HKWorkout) {
        let (name, symbol) = Self.kind(workout.workoutActivityType)
        self.init(id: workout.uuid, date: workout.startDate, minutes: workout.duration / 60, name: name, symbol: symbol,
                  calories: workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()))
    }

    private static func kind(_ type: HKWorkoutActivityType) -> (String, String) {
        switch type {
        case .badminton: ("Badminton", "figure.badminton")
        case .cycling: ("Vélo", "figure.outdoor.cycle")
        case .running: ("Course", "figure.run")
        case .walking: ("Marche", "figure.walk")
        case .hiking: ("Randonnée", "figure.hiking")
        case .swimming: ("Natation", "figure.pool.swim")
        case .traditionalStrengthTraining: ("Musculation", "dumbbell.fill")
        case .functionalStrengthTraining: ("Renforcement", "figure.strengthtraining.functional")
        case .coreTraining: ("Abdos et gainage", "figure.core.training")
        case .highIntensityIntervalTraining: ("Fractionné", "figure.highintensity.intervaltraining")
        case .mixedCardio: ("Cardio", "figure.mixed.cardio")
        case .rowing: ("Rameur", "figure.indoor.rowing")
        case .elliptical: ("Elliptique", "figure.elliptical")
        case .stairClimbing: ("Escaliers", "figure.stairs")
        case .yoga: ("Yoga", "figure.yoga")
        case .pilates: ("Pilates", "figure.pilates")
        case .flexibility: ("Souplesse", "figure.flexibility")
        case .cooldown: ("Retour au calme", "figure.cooldown")
        case .tennis: ("Tennis", "figure.tennis")
        case .tableTennis: ("Tennis de table", "figure.table.tennis")
        case .squash: ("Squash", "figure.squash")
        case .soccer: ("Football", "figure.indoor.soccer")
        case .basketball: ("Basket", "figure.basketball")
        case .climbing: ("Escalade", "figure.climbing")
        case .cardioDance, .socialDance: ("Danse", "figure.dance")
        default: ("Sport", "figure.mixed.cardio")
        }
    }
}
#endif
