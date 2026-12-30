import Foundation

// MARK: - Fitness Workouts

public enum WorkoutKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case running
    case walking
    case cycling
    case strength
    case hiit
    case swimming
    case yoga
    case rowing
    case hiking
    case other

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .running: return "Running"
        case .walking: return "Walking"
        case .cycling: return "Cycling"
        case .strength: return "Strength Training"
        case .hiit: return "HIIT"
        case .swimming: return "Swimming"
        case .yoga: return "Yoga"
        case .rowing: return "Rowing"
        case .hiking: return "Hiking"
        case .other: return "Other Workout"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .running: return "figure.run"
        case .walking: return "figure.walk"
        case .cycling: return "figure.outdoor.cycle"
        case .strength: return "dumbbell.fill"
        case .hiit: return "flame.fill"
        case .swimming: return "figure.pool.swim"
        case .yoga: return "figure.mind.and.body"
        case .rowing: return "oar.2.crossed"
        case .hiking: return "figure.hiking"
        case .other: return "figure.mixed.cardio"
        }
    }
}

public struct WorkoutRecord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var kind: WorkoutKind
    public var startDate: Date
    public var durationSeconds: Double
    public var distanceMeters: Double?
    public var activeCalories: Double
    public var averageHeartRate: Double?
    public var maxHeartRate: Double?
    public var notes: String
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        kind: WorkoutKind,
        startDate: Date = Date(),
        durationSeconds: Double,
        distanceMeters: Double? = nil,
        activeCalories: Double = 0,
        averageHeartRate: Double? = nil,
        maxHeartRate: Double? = nil,
        notes: String = "",
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.kind = kind
        self.startDate = startDate
        self.durationSeconds = max(0, durationSeconds)
        self.distanceMeters = distanceMeters
        self.activeCalories = max(0, activeCalories)
        self.averageHeartRate = averageHeartRate
        self.maxHeartRate = maxHeartRate
        self.notes = notes
        self.source = source
    }

    public var durationMinutes: Double { durationSeconds / 60.0 }

    /// Pace in minutes per kilometer if distance > 0
    public var paceMinPerKM: Double? {
        guard let distanceMeters, distanceMeters > 10 else { return nil }
        return (durationSeconds / 60.0) / (distanceMeters / 1000.0)
    }

    public var fingerprint: String {
        let bucket = Int(startDate.timeIntervalSince1970 / 60)
        return "workout|\(kind.rawValue)|\(bucket)|\(Int(durationSeconds))"
    }
}

// MARK: - Nutrition & Hydration

public enum MealKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast, lunch, dinner, snack
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public struct NutritionEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var mealKind: MealKind
    public var timestamp: Date
    public var calories: Double
    public var proteinGrams: Double
    public var carbsGrams: Double
    public var fatGrams: Double
    public var fiberGrams: Double
    public var sodiumMg: Double
    public var sugarGrams: Double
    public var source: DataSourceAttribution
    public var notes: String

    public init(
        id: UUID = UUID(),
        name: String,
        mealKind: MealKind = .lunch,
        timestamp: Date = Date(),
        calories: Double,
        proteinGrams: Double = 0,
        carbsGrams: Double = 0,
        fatGrams: Double = 0,
        fiberGrams: Double = 0,
        sodiumMg: Double = 0,
        sugarGrams: Double = 0,
        source: DataSourceAttribution = .userEntered(enteredAt: Date()),
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.mealKind = mealKind
        self.timestamp = timestamp
        self.calories = max(0, calories)
        self.proteinGrams = max(0, proteinGrams)
        self.carbsGrams = max(0, carbsGrams)
        self.fatGrams = max(0, fatGrams)
        self.fiberGrams = max(0, fiberGrams)
        self.sodiumMg = max(0, sodiumMg)
        self.sugarGrams = max(0, sugarGrams)
        self.source = source
        self.notes = notes
    }

    public var fingerprint: String {
        let bucket = Int(timestamp.timeIntervalSince1970 / 60)
        return "nutrition|\(name.lowercased())|\(mealKind.rawValue)|\(Int(calories))|\(bucket)"
    }
}

public struct HydrationEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var milliliters: Double
    public var beverageType: String
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        milliliters: Double,
        beverageType: String = "Water",
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.timestamp = timestamp
        self.milliliters = max(0, milliliters)
        self.beverageType = beverageType
        self.source = source
    }
}

// MARK: - Mental Wellness Journaling

public struct MoodJournalEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var moodScore: Int
    public var energyScore: Int
    public var stressScore: Int
    public var mindfulMinutes: Int
    public var emotions: [String]
    public var title: String
    public var body: String
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        moodScore: Int,
        energyScore: Int = 5,
        stressScore: Int = 5,
        mindfulMinutes: Int = 0,
        emotions: [String] = [],
        title: String = "",
        body: String = "",
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.timestamp = timestamp
        self.moodScore = max(1, min(10, moodScore))
        self.energyScore = max(1, min(10, energyScore))
        self.stressScore = max(1, min(10, stressScore))
        self.mindfulMinutes = max(0, mindfulMinutes)
        self.emotions = emotions
        self.title = title
        self.body = body
        self.source = source
    }

    public var fingerprint: String {
        let bucket = Int(timestamp.timeIntervalSince1970 / 300)
        return "mood|\(moodScore)|\(energyScore)|\(stressScore)|\(title.lowercased())|\(bucket)"
    }
}

// MARK: - Health Goals

public enum HealthGoalDomain: String, Codable, CaseIterable, Identifiable, Sendable {
    case steps
    case sleepHours
    case hydrationML
    case activeMinutes
    case systolicBP
    case medicationAdherence
    case mindfulMinutes
    case workoutsPerWeek

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .steps: return "Daily Steps"
        case .sleepHours: return "Nightly Sleep"
        case .hydrationML: return "Daily Hydration"
        case .activeMinutes: return "Weekly Active Minutes"
        case .systolicBP: return "Systolic BP Ceiling"
        case .medicationAdherence: return "Medication Adherence"
        case .mindfulMinutes: return "Weekly Mindful Minutes"
        case .workoutsPerWeek: return "Workouts Per Week"
        }
    }

    public var defaultUnit: String {
        switch self {
        case .steps: return "steps"
        case .sleepHours: return "hrs"
        case .hydrationML: return "mL"
        case .activeMinutes: return "min/wk"
        case .systolicBP: return "mmHg"
        case .medicationAdherence: return "%"
        case .mindfulMinutes: return "min/wk"
        case .workoutsPerWeek: return "sessions/wk"
        }
    }

    public var defaultIsUpperBound: Bool {
        self == .systolicBP
    }
}

public struct HealthGoal: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var domain: HealthGoalDomain
    public var targetValue: Double
    public var unit: String
    public var isUpperBound: Bool
    public var createdAt: Date
    public var isActive: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        domain: HealthGoalDomain,
        targetValue: Double,
        unit: String? = nil,
        isUpperBound: Bool? = nil,
        createdAt: Date = Date(),
        isActive: Bool = true
    ) {
        self.id = id
        self.title = title
        self.domain = domain
        self.targetValue = targetValue
        self.unit = unit ?? domain.defaultUnit
        self.isUpperBound = isUpperBound ?? domain.defaultIsUpperBound
        self.createdAt = createdAt
        self.isActive = isActive
    }
}
