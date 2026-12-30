import Foundation

// MARK: - Data Provenance

public enum DataSourceAttribution: Codable, Hashable, Sendable {
    case healthKit(sourceName: String, deviceName: String?)
    case imported(fileName: String, importedAt: Date)
    case userEntered(enteredAt: Date)
    case educationalSample(datasetName: String)

    public var shortLabel: String {
        switch self {
        case .healthKit(let sourceName, _):
            return sourceName.isEmpty ? "Apple Health" : sourceName
        case .imported(let fileName, _):
            return "Imported (\(fileName))"
        case .userEntered:
            return "User Entered"
        case .educationalSample:
            return "EDUCATIONAL SAMPLE"
        }
    }

    public var detailDescription: String {
        switch self {
        case .healthKit(let sourceName, let deviceName):
            if let deviceName, !deviceName.isEmpty {
                return "Authorized HealthKit · \(sourceName) (\(deviceName))"
            }
            return "Authorized HealthKit · \(sourceName)"
        case .imported(let fileName, let importedAt):
            return "Imported from \(fileName) on \(DateFormatter.healthShortDate.string(from: importedAt))"
        case .userEntered(let enteredAt):
            return "Entered manually on \(DateFormatter.healthShortDate.string(from: enteredAt))"
        case .educationalSample(let datasetName):
            return "Educational Sample Data (\(datasetName)) — Not Personal Measurement"
        }
    }

    public var isSample: Bool {
        if case .educationalSample = self { return true }
        return false
    }

    public var isPersonal: Bool { !isSample }
}

// MARK: - Unit & Appearance Preferences

public enum UnitSystem: String, Codable, CaseIterable, Identifiable, Sendable {
    case metric
    case imperial

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .metric: return "Metric (kg, cm, mL, km)"
        case .imperial: return "Imperial (lb, in, oz, mi)"
        }
    }
}

public enum AppAppearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case oledDark
    case light
    case system

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .oledDark: return "OLED Dark"
        case .light: return "Clinical Light"
        case .system: return "System"
        }
    }
}

public enum AccentPalette: String, Codable, CaseIterable, Identifiable, Sendable {
    case emerald
    case cyan
    case violet

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .emerald: return "Emerald Pulse"
        case .cyan: return "Bio Cyan"
        case .violet: return "Neural Violet"
        }
    }
}

// MARK: - Vitals & Biometric Samples

public enum VitalMetricKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case heartRate
    case restingHeartRate
    case hrvSDNN
    case vo2Max
    case respiratoryRate
    case oxygenSaturation
    case peakExpiratoryFlow
    case fev1
    case environmentalAudio
    case headphoneAudio
    case walkingSpeed
    case stepLength
    case walkingAsymmetry
    case doubleSupportTime
    case stairAscentSpeed
    case stairDescentSpeed
    case steps
    case activeEnergy
    case bodyWeight
    case bodyTemperature

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .heartRate: return "Heart Rate"
        case .restingHeartRate: return "Resting Heart Rate"
        case .hrvSDNN: return "HRV (SDNN)"
        case .vo2Max: return "Cardio Fitness (VO₂ Max)"
        case .respiratoryRate: return "Respiratory Rate"
        case .oxygenSaturation: return "Blood Oxygen (SpO₂)"
        case .peakExpiratoryFlow: return "Peak Expiratory Flow"
        case .fev1: return "FEV₁"
        case .environmentalAudio: return "Environmental Sound"
        case .headphoneAudio: return "Headphone Audio"
        case .walkingSpeed: return "Walking Speed"
        case .stepLength: return "Step Length"
        case .walkingAsymmetry: return "Walking Asymmetry"
        case .doubleSupportTime: return "Double Support Time"
        case .stairAscentSpeed: return "Stair Ascent Speed"
        case .stairDescentSpeed: return "Stair Descent Speed"
        case .steps: return "Steps"
        case .activeEnergy: return "Active Energy"
        case .bodyWeight: return "Body Weight"
        case .bodyTemperature: return "Body Temperature"
        }
    }

    public var canonicalUnit: String {
        switch self {
        case .heartRate, .restingHeartRate: return "bpm"
        case .hrvSDNN: return "ms"
        case .vo2Max: return "mL/kg·min"
        case .respiratoryRate: return "br/min"
        case .oxygenSaturation: return "%"
        case .peakExpiratoryFlow: return "L/min"
        case .fev1: return "L"
        case .environmentalAudio, .headphoneAudio: return "dBA"
        case .walkingSpeed, .stairAscentSpeed, .stairDescentSpeed: return "m/s"
        case .stepLength: return "cm"
        case .walkingAsymmetry, .doubleSupportTime: return "%"
        case .steps: return "steps"
        case .activeEnergy: return "kcal"
        case .bodyWeight: return "kg"
        case .bodyTemperature: return "°C"
        }
    }

    public var plausibleRange: ClosedRange<Double> {
        switch self {
        case .heartRate: return 25...240
        case .restingHeartRate: return 30...140
        case .hrvSDNN: return 5...300
        case .vo2Max: return 10...95
        case .respiratoryRate: return 4...60
        case .oxygenSaturation: return 50...100
        case .peakExpiratoryFlow: return 50...900
        case .fev1: return 0.3...8.0
        case .environmentalAudio, .headphoneAudio: return 20...135
        case .walkingSpeed: return 0.1...4.5
        case .stepLength: return 15...140
        case .walkingAsymmetry: return 0...100
        case .doubleSupportTime: return 5...70
        case .stairAscentSpeed, .stairDescentSpeed: return 0.05...2.5
        case .steps: return 0...150_000
        case .activeEnergy: return 0...12_000
        case .bodyWeight: return 2...400
        case .bodyTemperature: return 30...43
        }
    }
}

public struct VitalSample: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var kind: VitalMetricKind
    public var value: Double
    public var unit: String
    public var timestamp: Date
    public var source: DataSourceAttribution
    public var notes: String

    public init(
        id: UUID = UUID(),
        kind: VitalMetricKind,
        value: Double,
        unit: String? = nil,
        timestamp: Date = Date(),
        source: DataSourceAttribution = .userEntered(enteredAt: Date()),
        notes: String = ""
    ) {
        self.id = id
        self.kind = kind
        self.value = value
        self.unit = unit ?? kind.canonicalUnit
        self.timestamp = timestamp
        self.source = source
        self.notes = notes
    }

    public var fingerprint: String {
        let bucket = Int(timestamp.timeIntervalSince1970 / 60)
        return "vital|\(kind.rawValue)|\(String(format: "%.3f", value))|\(unit)|\(bucket)"
    }
}

// MARK: - Blood Pressure

public enum MeasurementArm: String, Codable, CaseIterable, Identifiable, Sendable {
    case left, right
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized + " Arm" }
}

public enum MeasurementPosture: String, Codable, CaseIterable, Identifiable, Sendable {
    case seated, standing, supine
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public enum BloodPressureCategory: String, Codable, Sendable {
    case normal = "Normal"
    case elevated = "Elevated"
    case stage1Hypertension = "Stage 1 Hypertension"
    case stage2Hypertension = "Stage 2 Hypertension"
    case hypertensiveCrisis = "Hypertensive Crisis"
}

public struct BloodPressureReading: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var systolic: Int
    public var diastolic: Int
    public var pulse: Int?
    public var arm: MeasurementArm
    public var posture: MeasurementPosture
    public var timestamp: Date
    public var source: DataSourceAttribution
    public var notes: String

    public init(
        id: UUID = UUID(),
        systolic: Int,
        diastolic: Int,
        pulse: Int? = nil,
        arm: MeasurementArm = .left,
        posture: MeasurementPosture = .seated,
        timestamp: Date = Date(),
        source: DataSourceAttribution = .userEntered(enteredAt: Date()),
        notes: String = ""
    ) {
        self.id = id
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
        self.arm = arm
        self.posture = posture
        self.timestamp = timestamp
        self.source = source
        self.notes = notes
    }

    public var pulsePressure: Int { max(0, systolic - diastolic) }
    public var meanArterialPressure: Double {
        Double(diastolic) + (Double(systolic - diastolic) / 3.0)
    }

    public var category: BloodPressureCategory {
        if systolic > 180 || diastolic > 120 { return .hypertensiveCrisis }
        if systolic >= 140 || diastolic >= 90 { return .stage2Hypertension }
        if systolic >= 130 || diastolic >= 80 { return .stage1Hypertension }
        if systolic >= 120 && diastolic < 80 { return .elevated }
        return .normal
    }

    public var fingerprint: String {
        let bucket = Int(timestamp.timeIntervalSince1970 / 60)
        return "bp|\(systolic)|\(diastolic)|\(pulse ?? -1)|\(bucket)"
    }
}

// MARK: - Sleep Intelligence

public enum SleepStageKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case awake
    case rem
    case core
    case deep

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .awake: return "Awake"
        case .rem: return "REM"
        case .core: return "Core"
        case .deep: return "Deep"
        }
    }
}

public struct SleepStageSegment: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var stage: SleepStageKind
    public var startDate: Date
    public var endDate: Date

    public init(id: UUID = UUID(), stage: SleepStageKind, startDate: Date, endDate: Date) {
        self.id = id
        self.stage = stage
        self.startDate = startDate
        self.endDate = max(startDate, endDate)
    }

    public var durationMinutes: Double {
        max(0, endDate.timeIntervalSince(startDate) / 60.0)
    }
}

public struct SleepSession: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var bedtime: Date
    public var wakeTime: Date
    public var segments: [SleepStageSegment]
    public var source: DataSourceAttribution
    public var notes: String

    public init(
        id: UUID = UUID(),
        bedtime: Date,
        wakeTime: Date,
        segments: [SleepStageSegment] = [],
        source: DataSourceAttribution = .userEntered(enteredAt: Date()),
        notes: String = ""
    ) {
        self.id = id
        self.bedtime = bedtime
        self.wakeTime = max(bedtime, wakeTime)
        self.segments = segments
        self.source = source
        self.notes = notes
    }

    public var timeInBedMinutes: Double {
        max(0, wakeTime.timeIntervalSince(bedtime) / 60.0)
    }

    public var totalSleepMinutes: Double {
        if segments.isEmpty {
            return timeInBedMinutes
        }
        return segments
            .filter { $0.stage != .awake }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    public var efficiencyPercent: Double {
        guard timeInBedMinutes > 0 else { return 0 }
        return min(100, (totalSleepMinutes / timeInBedMinutes) * 100.0)
    }

    public func minutes(for stage: SleepStageKind) -> Double {
        segments.filter { $0.stage == stage }.reduce(0) { $0 + $1.durationMinutes }
    }

    public var fingerprint: String {
        let b = Int(bedtime.timeIntervalSince1970 / 300)
        let w = Int(wakeTime.timeIntervalSince1970 / 300)
        return "sleep|\(b)|\(w)|\(Int(totalSleepMinutes))"
    }
}

// MARK: - Formatting Helpers

public extension DateFormatter {
    static let healthShortDate: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static let healthDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    static let healthISO8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
}
