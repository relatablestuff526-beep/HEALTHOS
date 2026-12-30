import Foundation

// MARK: - Dashboard Configuration

public enum DashboardCardID: String, Codable, CaseIterable, Identifiable, Sendable {
    case vitalityOverview
    case cardiacSummary
    case bloodPressure
    case sleepSummary
    case respiratorySummary
    case medicationsToday
    case hydrationTracker
    case fitnessActivity
    case mentalWellness
    case goalsProgress
    case upcomingAppointments
    case emergencyCard

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .vitalityOverview: return "Vitality Overview"
        case .cardiacSummary: return "Cardiac Telemetry"
        case .bloodPressure: return "Blood Pressure"
        case .sleepSummary: return "Sleep Intelligence"
        case .respiratorySummary: return "Respiratory Health"
        case .medicationsToday: return "Medications Today"
        case .hydrationTracker: return "Hydration & Nutrition"
        case .fitnessActivity: return "Fitness & Movement"
        case .mentalWellness: return "Mental Wellness"
        case .goalsProgress: return "Health Goals"
        case .upcomingAppointments: return "Upcoming Appointments"
        case .emergencyCard: return "Emergency ICE Access"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .vitalityOverview: return "waveform.path.ecg.rectangle.fill"
        case .cardiacSummary: return "heart.fill"
        case .bloodPressure: return "gauge.with.dots.needle.67percent"
        case .sleepSummary: return "moon.stars.fill"
        case .respiratorySummary: return "lungs.fill"
        case .medicationsToday: return "pills.fill"
        case .hydrationTracker: return "drop.fill"
        case .fitnessActivity: return "figure.run"
        case .mentalWellness: return "brain.head.profile"
        case .goalsProgress: return "target"
        case .upcomingAppointments: return "calendar.badge.clock"
        case .emergencyCard: return "cross.case.fill"
        }
    }
}

public struct DashboardConfiguration: Codable, Hashable, Sendable {
    public var orderedCards: [DashboardCardID]
    public var hiddenCards: Set<DashboardCardID>
    public var appearance: AppAppearance
    public var accent: AccentPalette
    public var unitSystem: UnitSystem
    public var compactMode: Bool
    public var dailyHydrationTargetML: Double
    public var dailySleepTargetHours: Double
    public var dailyCalorieTarget: Double
    public var userAgeYears: Int

    public init(
        orderedCards: [DashboardCardID] = DashboardCardID.allCases,
        hiddenCards: Set<DashboardCardID> = [],
        appearance: AppAppearance = .oledDark,
        accent: AccentPalette = .emerald,
        unitSystem: UnitSystem = .imperial,
        compactMode: Bool = false,
        dailyHydrationTargetML: Double = 2500,
        dailySleepTargetHours: Double = 8.0,
        dailyCalorieTarget: Double = 2100,
        userAgeYears: Int = 35
    ) {
        self.orderedCards = orderedCards
        self.hiddenCards = hiddenCards
        self.appearance = appearance
        self.accent = accent
        self.unitSystem = unitSystem
        self.compactMode = compactMode
        self.dailyHydrationTargetML = dailyHydrationTargetML
        self.dailySleepTargetHours = dailySleepTargetHours
        self.dailyCalorieTarget = dailyCalorieTarget
        self.userAgeYears = max(10, min(115, userAgeYears))
    }

    public var visibleCards: [DashboardCardID] {
        orderedCards.filter { !hiddenCards.contains($0) }
    }
}

// MARK: - Security & Audit

public struct SecuritySettings: Codable, Hashable, Sendable {
    public var biometricLockEnabled: Bool
    public var autoLockSeconds: Int
    public var privacyScreenBlurEnabled: Bool
    public var maskNotificationContent: Bool
    public var shareSummaryWithWidgets: Bool

    public init(
        biometricLockEnabled: Bool = false,
        autoLockSeconds: Int = 60,
        privacyScreenBlurEnabled: Bool = true,
        maskNotificationContent: Bool = true,
        shareSummaryWithWidgets: Bool = false
    ) {
        self.biometricLockEnabled = biometricLockEnabled
        self.autoLockSeconds = max(0, autoLockSeconds)
        self.privacyScreenBlurEnabled = privacyScreenBlurEnabled
        self.maskNotificationContent = maskNotificationContent
        self.shareSummaryWithWidgets = shareSummaryWithWidgets
    }
}

public enum AuditEventKind: String, Codable, CaseIterable, Sendable {
    case vaultCreated
    case vaultUnlocked
    case vaultLocked
    case authFailed
    case recordAdded
    case recordUpdated
    case recordDeleted
    case healthKitSync
    case dataImported
    case dataExported
    case sampleDataEnabled
    case sampleDataCleared
    case secureWipe
    case permissionUpdated
}

public struct AuditLogEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var kind: AuditEventKind
    public var category: String
    /// Strictly non-PHI summary message
    public var summary: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        kind: AuditEventKind,
        category: String,
        summary: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.category = category
        self.summary = summary
    }
}

// MARK: - Unified Timeline

public enum TimelineCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case vital
    case bloodPressure
    case sleep
    case lab
    case medication
    case medicalRecord
    case workout
    case nutrition
    case mood
    case allergy
    case immunization
    case appointment

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .vital: return "Vitals"
        case .bloodPressure: return "Blood Pressure"
        case .sleep: return "Sleep"
        case .lab: return "Labs"
        case .medication: return "Medications"
        case .medicalRecord: return "Records"
        case .workout: return "Workouts"
        case .nutrition: return "Nutrition"
        case .mood: return "Wellness"
        case .allergy: return "Allergies"
        case .immunization: return "Immunizations"
        case .appointment: return "Appointments"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .vital: return "waveform.path.ecg"
        case .bloodPressure: return "gauge.with.dots.needle.67percent"
        case .sleep: return "moon.zzz.fill"
        case .lab: return "testtube.2"
        case .medication: return "pills.fill"
        case .medicalRecord: return "doc.text.fill"
        case .workout: return "figure.run"
        case .nutrition: return "fork.knife"
        case .mood: return "brain.head.profile"
        case .allergy: return "exclamationmark.shield.fill"
        case .immunization: return "syringe.fill"
        case .appointment: return "calendar"
        }
    }
}

public struct TimelineEvent: Identifiable, Hashable, Sendable {
    public var id: String
    public var timestamp: Date
    public var category: TimelineCategory
    public var title: String
    public var subtitle: String
    public var source: DataSourceAttribution
    public var badgeText: String

    public init(
        id: String,
        timestamp: Date,
        category: TimelineCategory,
        title: String,
        subtitle: String,
        source: DataSourceAttribution,
        badgeText: String = ""
    ) {
        self.id = id
        self.timestamp = timestamp
        self.category = category
        self.title = title
        self.subtitle = subtitle
        self.source = source
        self.badgeText = badgeText
    }
}

// MARK: - Research Library

public struct ResearchSection: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var heading: String
    public var content: String

    public init(id: UUID = UUID(), heading: String, content: String) {
        self.id = id
        self.heading = heading
        self.content = content
    }
}

public struct ResearchArticle: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var category: String
    public var summary: String
    public var keyTakeaways: [String]
    public var sections: [ResearchSection]
    public var citation: String
    public var lastReviewed: String

    public init(
        id: String,
        title: String,
        category: String,
        summary: String,
        keyTakeaways: [String],
        sections: [ResearchSection],
        citation: String,
        lastReviewed: String
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.summary = summary
        self.keyTakeaways = keyTakeaways
        self.sections = sections
        self.citation = citation
        self.lastReviewed = lastReviewed
    }
}

// MARK: - Root Vault Snapshot & Widget Snapshot

public struct HealthVaultSnapshot: Codable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var updatedAt: Date
    public var hasCompletedOnboarding: Bool
    public var educationalSampleEnabled: Bool
    public var vitals: [VitalSample]
    public var bloodPressureReadings: [BloodPressureReading]
    public var sleepSessions: [SleepSession]
    public var medicalRecords: [MedicalRecord]
    public var labPanels: [LabPanel]
    public var medications: [MedicationItem]
    public var medicationDoseLogs: [MedicationDoseLog]
    public var allergies: [AllergyRecord]
    public var immunizations: [ImmunizationRecord]
    public var providers: [CareProvider]
    public var appointments: [AppointmentItem]
    public var emergencyProfile: EmergencyMedicalProfile
    public var workouts: [WorkoutRecord]
    public var nutritionEntries: [NutritionEntry]
    public var hydrationEntries: [HydrationEntry]
    public var moodEntries: [MoodJournalEntry]
    public var goals: [HealthGoal]
    public var bookmarkedArticleIDs: Set<String>
    public var dashboardConfig: DashboardConfiguration
    public var securitySettings: SecuritySettings
    public var auditLog: [AuditLogEntry]

    public init(
        schemaVersion: Int = HealthVaultSnapshot.currentSchemaVersion,
        updatedAt: Date = Date(),
        hasCompletedOnboarding: Bool = false,
        educationalSampleEnabled: Bool = false,
        vitals: [VitalSample] = [],
        bloodPressureReadings: [BloodPressureReading] = [],
        sleepSessions: [SleepSession] = [],
        medicalRecords: [MedicalRecord] = [],
        labPanels: [LabPanel] = [],
        medications: [MedicationItem] = [],
        medicationDoseLogs: [MedicationDoseLog] = [],
        allergies: [AllergyRecord] = [],
        immunizations: [ImmunizationRecord] = [],
        providers: [CareProvider] = [],
        appointments: [AppointmentItem] = [],
        emergencyProfile: EmergencyMedicalProfile = EmergencyMedicalProfile(),
        workouts: [WorkoutRecord] = [],
        nutritionEntries: [NutritionEntry] = [],
        hydrationEntries: [HydrationEntry] = [],
        moodEntries: [MoodJournalEntry] = [],
        goals: [HealthGoal] = [],
        bookmarkedArticleIDs: Set<String> = [],
        dashboardConfig: DashboardConfiguration = DashboardConfiguration(),
        securitySettings: SecuritySettings = SecuritySettings(),
        auditLog: [AuditLogEntry] = []
    ) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.educationalSampleEnabled = educationalSampleEnabled
        self.vitals = vitals
        self.bloodPressureReadings = bloodPressureReadings
        self.sleepSessions = sleepSessions
        self.medicalRecords = medicalRecords
        self.labPanels = labPanels
        self.medications = medications
        self.medicationDoseLogs = medicationDoseLogs
        self.allergies = allergies
        self.immunizations = immunizations
        self.providers = providers
        self.appointments = appointments
        self.emergencyProfile = emergencyProfile
        self.workouts = workouts
        self.nutritionEntries = nutritionEntries
        self.hydrationEntries = hydrationEntries
        self.moodEntries = moodEntries
        self.goals = goals
        self.bookmarkedArticleIDs = bookmarkedArticleIDs
        self.dashboardConfig = dashboardConfig
        self.securitySettings = securitySettings
        self.auditLog = auditLog
    }
}

public struct WidgetHealthSnapshot: Codable, Sendable, Equatable {
    public var generatedAt: Date
    public var privacyRedacted: Bool
    public var isEducationalSample: Bool
    public var latestHeartRateBPM: Int?
    public var latestSpO2Percent: Int?
    public var latestBloodPressureText: String?
    public var todayHydrationML: Int
    public var hydrationTargetML: Int
    public var activeMedicationsCount: Int
    public var nextAppointmentTitle: String?
    public var vitalityScore: Int?

    public init(
        generatedAt: Date = Date(),
        privacyRedacted: Bool = true,
        isEducationalSample: Bool = false,
        latestHeartRateBPM: Int? = nil,
        latestSpO2Percent: Int? = nil,
        latestBloodPressureText: String? = nil,
        todayHydrationML: Int = 0,
        hydrationTargetML: Int = 2500,
        activeMedicationsCount: Int = 0,
        nextAppointmentTitle: String? = nil,
        vitalityScore: Int? = nil
    ) {
        self.generatedAt = generatedAt
        self.privacyRedacted = privacyRedacted
        self.isEducationalSample = isEducationalSample
        self.latestHeartRateBPM = latestHeartRateBPM
        self.latestSpO2Percent = latestSpO2Percent
        self.latestBloodPressureText = latestBloodPressureText
        self.todayHydrationML = todayHydrationML
        self.hydrationTargetML = hydrationTargetML
        self.activeMedicationsCount = activeMedicationsCount
        self.nextAppointmentTitle = nextAppointmentTitle
        self.vitalityScore = vitalityScore
    }
}
