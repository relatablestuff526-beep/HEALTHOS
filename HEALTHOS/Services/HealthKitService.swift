import Foundation
import HealthKit

public enum HealthKitPermissionState: String, Codable, Sendable {
    case unavailable
    case notDetermined
    case authorized
    case partiallyAuthorized
    case denied
}

public struct HealthKitSyncResult: Sendable, Equatable {
    public var vitals: [VitalSample]
    public var bloodPressureReadings: [BloodPressureReading]
    public var sleepSessions: [SleepSession]
    public var workouts: [WorkoutRecord]
    public var permissionState: HealthKitPermissionState
    public var warnings: [String]
    public var syncedAt: Date

    public init(
        vitals: [VitalSample] = [],
        bloodPressureReadings: [BloodPressureReading] = [],
        sleepSessions: [SleepSession] = [],
        workouts: [WorkoutRecord] = [],
        permissionState: HealthKitPermissionState = .authorized,
        warnings: [String] = [],
        syncedAt: Date = Date()
    ) {
        self.vitals = vitals
        self.bloodPressureReadings = bloodPressureReadings
        self.sleepSessions = sleepSessions
        self.workouts = workouts
        self.permissionState = permissionState
        self.warnings = warnings
        self.syncedAt = syncedAt
    }

    public var totalRecordCount: Int {
        vitals.count + bloodPressureReadings.count + sleepSessions.count + workouts.count
    }
}

public enum HealthKitServiceError: Error, LocalizedError, Equatable {
    case healthDataUnavailable
    case permissionDenied
    case queryInterrupted(String)
    case unsupportedDataType(String)

    public var errorDescription: String? {
        switch self {
        case .healthDataUnavailable:
            return "Apple Health is not available on this device."
        case .permissionDenied:
            return "HealthKit authorization was denied. You can enable access in iOS Settings > Health."
        case .queryInterrupted(let reason):
            return "HealthKit query was interrupted: \(reason)"
        case .unsupportedDataType(let name):
            return "HealthKit data type '\(name)' is unavailable on this OS version."
        }
    }
}

public protocol HealthKitManaging: Sendable {
    var isHealthDataAvailable: Bool { get }
    func currentPermissionState() -> HealthKitPermissionState
    func requestAuthorization() async throws -> HealthKitPermissionState
    func fetchRecentData(daysBack: Int) async throws -> HealthKitSyncResult
    func saveBloodPressure(_ reading: BloodPressureReading) async throws
    func saveHydration(milliliters: Double, date: Date) async throws
    func enableBackgroundDelivery() async
}

/// Official Apple HealthKit public API implementation.
/// Strictly respects user privacy controls and Apple public API boundaries.
public final class AppleHealthKitService: HealthKitManaging, @unchecked Sendable {
    private let store: HKHealthStore?

    public init() {
        if HKHealthStore.isHealthDataAvailable() {
            self.store = HKHealthStore()
        } else {
            self.store = nil
        }
    }

    public var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public static func readObjectTypes() -> Set<HKObjectType> {
        var types = Set<HKObjectType>()
        let quantityIDs: [HKQuantityTypeIdentifier] = [
            .heartRate,
            .restingHeartRate,
            .heartRateVariabilitySDNN,
            .vo2Max,
            .respiratoryRate,
            .oxygenSaturation,
            .peakExpiratoryFlowRate,
            .forcedExpiratoryVolume1,
            .bloodPressureSystolic,
            .bloodPressureDiastolic,
            .environmentalAudioExposure,
            .headphoneAudioExposure,
            .walkingSpeed,
            .walkingStepLength,
            .walkingAsymmetryPercentage,
            .walkingDoubleSupportPercentage,
            .stairAscentSpeed,
            .stairDescentSpeed,
            .stepCount,
            .activeEnergyBurned,
            .bodyMass,
            .bodyTemperature,
            .dietaryWater
        ]
        for id in quantityIDs {
            if let t = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(t)
            }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleep)
        }
        types.insert(HKObjectType.workoutType())
        return types
    }

    public static func shareSampleTypes() -> Set<HKSampleType> {
        var types = Set<HKSampleType>()
        let shareIDs: [HKQuantityTypeIdentifier] = [
            .bloodPressureSystolic,
            .bloodPressureDiastolic,
            .dietaryWater,
            .bodyMass
        ]
        for id in shareIDs {
            if let t = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(t)
            }
        }
        return types
    }

    public func currentPermissionState() -> HealthKitPermissionState {
        guard let store, isHealthDataAvailable else { return .unavailable }
        // Note: Apple HealthKit deliberately hides read authorization status to protect privacy.
        // We inspect write status for shareable types as an indicator while treating read queries gracefully.
        let shareTypes = Array(Self.shareSampleTypes())
        let statuses = shareTypes.map { store.authorizationStatus(for: $0) }
        if statuses.allSatisfy({ $0 == .notDetermined }) {
            return .notDetermined
        }
        if statuses.allSatisfy({ $0 == .sharingAuthorized }) {
            return .authorized
        }
        if statuses.contains(.sharingAuthorized) {
            return .partiallyAuthorized
        }
        return .denied
    }

    public func requestAuthorization() async throws -> HealthKitPermissionState {
        guard let store, isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        try await store.requestAuthorization(toShare: Self.shareSampleTypes(), read: Self.readObjectTypes())
        let state = currentPermissionState()
        HealthLogger.shared.info("HealthKit authorization flow completed", category: "healthkit")
        return state == .notDetermined ? .authorized : state
    }

    public func enableBackgroundDelivery() async {
        guard let store, isHealthDataAvailable else { return }
        let monitored: [HKQuantityTypeIdentifier] = [.heartRate, .oxygenSaturation, .stepCount]
        for id in monitored {
            if let qType = HKObjectType.quantityType(forIdentifier: id) {
                do {
                    try await store.enableBackgroundDelivery(for: qType, frequency: .hourly)
                } catch {
                    HealthLogger.shared.warning("Background delivery skipped for metric", category: "healthkit")
                }
            }
        }
    }

    public func fetchRecentData(daysBack: Int = 14) async throws -> HealthKitSyncResult {
        guard let store, isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -max(1, daysBack), to: endDate) ?? endDate
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)

        var vitals: [VitalSample] = []
        var warnings: [String] = []

        let mappings: [(HKQuantityTypeIdentifier, VitalMetricKind, HKUnit, Double)] = [
            (.heartRate, .heartRate, HKUnit.count().unitDivided(by: .minute()), 1.0),
            (.restingHeartRate, .restingHeartRate, HKUnit.count().unitDivided(by: .minute()), 1.0),
            (.heartRateVariabilitySDNN, .hrvSDNN, .secondUnit(with: .milli), 1.0),
            (.vo2Max, .vo2Max, HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute())), 1.0),
            (.respiratoryRate, .respiratoryRate, HKUnit.count().unitDivided(by: .minute()), 1.0),
            (.oxygenSaturation, .oxygenSaturation, .percent(), 100.0),
            (.peakExpiratoryFlowRate, .peakExpiratoryFlow, HKUnit.liter().unitDivided(by: .minute()), 1.0),
            (.forcedExpiratoryVolume1, .fev1, .liter(), 1.0),
            (.environmentalAudioExposure, .environmentalAudio, .decibelAWeightedSoundPressureLevel(), 1.0),
            (.headphoneAudioExposure, .headphoneAudio, .decibelAWeightedSoundPressureLevel(), 1.0),
            (.walkingSpeed, .walkingSpeed, HKUnit.meter().unitDivided(by: .second()), 1.0),
            (.walkingStepLength, .stepLength, .meterUnit(with: .centi), 1.0),
            (.walkingAsymmetryPercentage, .walkingAsymmetry, .percent(), 100.0),
            (.walkingDoubleSupportPercentage, .doubleSupportTime, .percent(), 100.0),
            (.stairAscentSpeed, .stairAscentSpeed, HKUnit.meter().unitDivided(by: .second()), 1.0),
            (.stairDescentSpeed, .stairDescentSpeed, HKUnit.meter().unitDivided(by: .second()), 1.0),
            (.stepCount, .steps, .count(), 1.0),
            (.activeEnergyBurned, .activeEnergy, .kilocalorie(), 1.0),
            (.bodyMass, .bodyWeight, .gramUnit(with: .kilo), 1.0),
            (.bodyTemperature, .bodyTemperature, .degreeCelsius(), 1.0)
        ]

        for (identifier, kind, unit, scale) in mappings {
            guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else {
                warnings.append("Unavailable metric type: \(kind.displayName)")
                continue
            }
            do {
                let samples = try await queryQuantitySamples(store: store, type: qType, predicate: predicate, limit: 150)
                for s in samples {
                    let val = s.quantity.doubleValue(for: unit) * scale
                    let src = DataSourceAttribution.healthKit(
                        sourceName: s.sourceRevision.source.name,
                        deviceName: s.device?.name
                    )
                    vitals.append(VitalSample(kind: kind, value: val, unit: kind.canonicalUnit, timestamp: s.endDate, source: src))
                }
            } catch {
                warnings.append("Could not query \(kind.displayName)")
            }
        }

        let bpReadings = (try? await queryBloodPressure(store: store, predicate: predicate)) ?? []
        let sleepSessions = (try? await querySleepSessions(store: store, predicate: predicate)) ?? []
        let workouts = (try? await queryWorkouts(store: store, predicate: predicate)) ?? []

        return HealthKitSyncResult(
            vitals: vitals,
            bloodPressureReadings: bpReadings,
            sleepSessions: sleepSessions,
            workouts: workouts,
            permissionState: currentPermissionState(),
            warnings: warnings,
            syncedAt: Date()
        )
    }

    public func saveBloodPressure(_ reading: BloodPressureReading) async throws {
        guard let store, isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        guard let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic),
              let corrType = HKObjectType.correlationType(forIdentifier: .bloodPressure) else {
            throw HealthKitServiceError.unsupportedDataType("BloodPressure")
        }
        let sysSample = HKQuantitySample(type: sysType, quantity: HKQuantity(unit: .millimeterOfMercury(), doubleValue: Double(reading.systolic)), start: reading.timestamp, end: reading.timestamp)
        let diaSample = HKQuantitySample(type: diaType, quantity: HKQuantity(unit: .millimeterOfMercury(), doubleValue: Double(reading.diastolic)), start: reading.timestamp, end: reading.timestamp)
        let correlation = HKCorrelation(type: corrType, start: reading.timestamp, end: reading.timestamp, objects: [sysSample, diaSample])
        try await store.save(correlation)
    }

    public func saveHydration(milliliters: Double, date: Date) async throws {
        guard let store, isHealthDataAvailable else {
            throw HealthKitServiceError.healthDataUnavailable
        }
        guard let waterType = HKObjectType.quantityType(forIdentifier: .dietaryWater) else {
            throw HealthKitServiceError.unsupportedDataType("DietaryWater")
        }
        let sample = HKQuantitySample(type: waterType, quantity: HKQuantity(unit: .literUnit(with: .milli), doubleValue: milliliters), start: date, end: date)
        try await store.save(sample)
    }

    // MARK: - Private Query Wrappers

    private func queryQuantitySamples(
        store: HKHealthStore,
        type: HKQuantityType,
        predicate: NSPredicate,
        limit: Int
    ) async throws -> [HKQuantitySample] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (results as? [HKQuantitySample]) ?? [])
                }
            }
            store.execute(query)
        }
    }

    private func queryBloodPressure(store: HKHealthStore, predicate: NSPredicate) async throws -> [BloodPressureReading] {
        guard let bpType = HKObjectType.correlationType(forIdentifier: .bloodPressure),
              let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) else {
            return []
        }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKCorrelationQuery(type: bpType, predicate: predicate, samplePredicates: nil) { _, correlations, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let mapped: [BloodPressureReading] = (correlations ?? []).compactMap { corr in
                    guard let sys = (corr.objects(for: sysType).first as? HKQuantitySample)?.quantity.doubleValue(for: .millimeterOfMercury()),
                          let dia = (corr.objects(for: diaType).first as? HKQuantitySample)?.quantity.doubleValue(for: .millimeterOfMercury()) else {
                        return nil
                    }
                    let src = DataSourceAttribution.healthKit(
                        sourceName: corr.sourceRevision.source.name,
                        deviceName: corr.device?.name
                    )
                    return BloodPressureReading(
                        systolic: Int(sys.rounded()),
                        diastolic: Int(dia.rounded()),
                        timestamp: corr.endDate,
                        source: src
                    )
                }
                continuation.resume(returning: mapped)
            }
            store.execute(query)
        }
    }

    private func querySleepSessions(store: HKHealthStore, predicate: NSPredicate) async throws -> [SleepSession] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let samples: [HKCategorySample] = try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 400, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (results as? [HKCategorySample]) ?? [])
                }
            }
            store.execute(query)
        }
        return Self.mapHealthKitSleepSamples(samples)
    }

    /// Maps raw HealthKit sleep category samples into grouped nightly SleepSessions.
    public static func mapHealthKitSleepSamples(_ samples: [HKCategorySample]) -> [SleepSession] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: samples) { sample -> Date in
            let shifted = sample.endDate.addingTimeInterval(-6 * 3600)
            return calendar.startOfDay(for: shifted)
        }
        return grouped.values.compactMap { nightSamples in
            let sorted = nightSamples.sorted { $0.startDate < $1.startDate }
            guard let first = sorted.first, let last = sorted.last else { return nil }
            let segments: [SleepStageSegment] = sorted.compactMap { sample in
                let stage: SleepStageKind
                switch sample.value {
                case HKCategoryValueSleepAnalysis.awake.rawValue:
                    stage = .awake
                case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
                    stage = .rem
                case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
                    stage = .deep
                case HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                     HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                    stage = .core
                default:
                    return nil
                }
                return SleepStageSegment(stage: stage, startDate: sample.startDate, endDate: sample.endDate)
            }
            guard !segments.isEmpty else { return nil }
            let src = DataSourceAttribution.healthKit(
                sourceName: first.sourceRevision.source.name,
                deviceName: first.device?.name
            )
            return SleepSession(bedtime: first.startDate, wakeTime: last.endDate, segments: segments, source: src)
        }.sorted { $0.wakeTime > $1.wakeTime }
    }

    private func queryWorkouts(store: HKHealthStore, predicate: NSPredicate) async throws -> [WorkoutRecord] {
        let hkWorkouts: [HKWorkout] = try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate, limit: 100, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (results as? [HKWorkout]) ?? [])
                }
            }
            store.execute(query)
        }
        return hkWorkouts.map { Self.mapHKWorkout($0) }
    }

    public static func mapHKWorkout(_ workout: HKWorkout) -> WorkoutRecord {
        let kind: WorkoutKind
        switch workout.workoutActivityType {
        case .running: kind = .running
        case .walking: kind = .walking
        case .cycling: kind = .cycling
        case .traditionalStrengthTraining, .functionalStrengthTraining: kind = .strength
        case .highIntensityIntervalTraining: kind = .hiit
        case .swimming: kind = .swimming
        case .yoga: kind = .yoga
        case .rowing: kind = .rowing
        case .hiking: kind = .hiking
        default: kind = .other
        }
        let energyType = HKQuantityType(.activeEnergyBurned)
        let calories = workout.statistics(for: energyType)?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
        let distance = workout.totalDistance?.doubleValue(for: .meter())
        let src = DataSourceAttribution.healthKit(
            sourceName: workout.sourceRevision.source.name,
            deviceName: workout.device?.name
        )
        return WorkoutRecord(
            kind: kind,
            startDate: workout.startDate,
            durationSeconds: workout.duration,
            distanceMeters: distance,
            activeCalories: calories,
            source: src
        )
    }
}
