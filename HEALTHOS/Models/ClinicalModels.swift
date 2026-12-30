import Foundation

// MARK: - Medical Records

public enum MedicalRecordCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case visitSummary
    case imaging
    case discharge
    case referral
    case insurance
    case prescription
    case labAttachment
    case other

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .visitSummary: return "Visit Summary"
        case .imaging: return "Imaging Report"
        case .discharge: return "Discharge Summary"
        case .referral: return "Referral"
        case .insurance: return "Insurance"
        case .prescription: return "Prescription"
        case .labAttachment: return "Lab Attachment"
        case .other: return "Other Document"
        }
    }
}

public struct MedicalRecord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var category: MedicalRecordCategory
    public var providerName: String
    public var facilityName: String
    public var recordDate: Date
    public var summary: String
    public var ocrExtractedText: String
    public var attachmentFileName: String?
    public var attachmentMIMEType: String?
    public var tags: [String]
    public var source: DataSourceAttribution
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        category: MedicalRecordCategory = .visitSummary,
        providerName: String = "",
        facilityName: String = "",
        recordDate: Date = Date(),
        summary: String = "",
        ocrExtractedText: String = "",
        attachmentFileName: String? = nil,
        attachmentMIMEType: String? = nil,
        tags: [String] = [],
        source: DataSourceAttribution = .userEntered(enteredAt: Date()),
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.providerName = providerName
        self.facilityName = facilityName
        self.recordDate = recordDate
        self.summary = summary
        self.ocrExtractedText = ocrExtractedText
        self.attachmentFileName = attachmentFileName
        self.attachmentMIMEType = attachmentMIMEType
        self.tags = tags
        self.source = source
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var fingerprint: String {
        let day = Int(recordDate.timeIntervalSince1970 / 86400)
        return "record|\(title.lowercased())|\(category.rawValue)|\(providerName.lowercased())|\(day)"
    }
}

// MARK: - Laboratory Management

public enum LabFlag: String, Codable, Sendable {
    case criticalLow = "Critical Low"
    case low = "Low"
    case normal = "Normal"
    case high = "High"
    case criticalHigh = "Critical High"
    case unknown = "Unclassified"
}

public struct LabBiomarker: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var loincCode: String
    public var value: Double
    public var unit: String
    public var referenceLow: Double?
    public var referenceHigh: Double?
    public var criticalLow: Double?
    public var criticalHigh: Double?
    public var notes: String

    public init(
        id: UUID = UUID(),
        name: String,
        loincCode: String = "",
        value: Double,
        unit: String,
        referenceLow: Double? = nil,
        referenceHigh: Double? = nil,
        criticalLow: Double? = nil,
        criticalHigh: Double? = nil,
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.loincCode = loincCode
        self.value = value
        self.unit = unit
        self.referenceLow = referenceLow
        self.referenceHigh = referenceHigh
        self.criticalLow = criticalLow
        self.criticalHigh = criticalHigh
        self.notes = notes
    }

    public var flag: LabFlag {
        if let criticalLow, value < criticalLow { return .criticalLow }
        if let criticalHigh, value > criticalHigh { return .criticalHigh }
        if let referenceLow, value < referenceLow { return .low }
        if let referenceHigh, value > referenceHigh { return .high }
        if referenceLow != nil || referenceHigh != nil { return .normal }
        return .unknown
    }

    public var referenceRangeDescription: String {
        switch (referenceLow, referenceHigh) {
        case let (low?, high?):
            return "\(formatLabNum(low)) – \(formatLabNum(high)) \(unit)"
        case let (low?, nil):
            return "≥ \(formatLabNum(low)) \(unit)"
        case let (nil, high?):
            return "≤ \(formatLabNum(high)) \(unit)"
        case (nil, nil):
            return "No reference range"
        }
    }

    private func formatLabNum(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", v) : String(format: "%.2f", v)
    }
}

public struct LabPanel: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var panelName: String
    public var labFacility: String
    public var orderingProvider: String
    public var collectedAt: Date
    public var reportedAt: Date
    public var biomarkers: [LabBiomarker]
    public var notes: String
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        panelName: String,
        labFacility: String = "",
        orderingProvider: String = "",
        collectedAt: Date = Date(),
        reportedAt: Date = Date(),
        biomarkers: [LabBiomarker] = [],
        notes: String = "",
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.panelName = panelName
        self.labFacility = labFacility
        self.orderingProvider = orderingProvider
        self.collectedAt = collectedAt
        self.reportedAt = reportedAt
        self.biomarkers = biomarkers
        self.notes = notes
        self.source = source
    }

    public var abnormalCount: Int {
        biomarkers.filter { $0.flag != .normal && $0.flag != .unknown }.count
    }

    public var fingerprint: String {
        let day = Int(collectedAt.timeIntervalSince1970 / 86400)
        let bioSig = biomarkers.map { "\($0.name.lowercased()):\(String(format: "%.2f", $0.value))" }.sorted().joined(separator: ",")
        return "lab|\(panelName.lowercased())|\(day)|\(bioSig)"
    }
}

// MARK: - Medications

public enum MedicationFrequency: String, Codable, CaseIterable, Identifiable, Sendable {
    case onceDaily
    case twiceDaily
    case threeTimesDaily
    case fourTimesDaily
    case weekly
    case asNeeded

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .onceDaily: return "Once Daily"
        case .twiceDaily: return "Twice Daily"
        case .threeTimesDaily: return "Three Times Daily"
        case .fourTimesDaily: return "Four Times Daily"
        case .weekly: return "Weekly"
        case .asNeeded: return "As Needed (PRN)"
        }
    }

    public var expectedDailyDoses: Double {
        switch self {
        case .onceDaily: return 1
        case .twiceDaily: return 2
        case .threeTimesDaily: return 3
        case .fourTimesDaily: return 4
        case .weekly: return 1.0 / 7.0
        case .asNeeded: return 0
        }
    }
}

public enum MedicationRoute: String, Codable, CaseIterable, Identifiable, Sendable {
    case oral, topical, inhaled, subcutaneous, ophthalmic, other
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public struct ScheduledClockTime: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int

    public init(id: UUID = UUID(), hour: Int, minute: Int) {
        self.id = id
        self.hour = max(0, min(23, hour))
        self.minute = max(0, min(59, minute))
    }

    public var formatted: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

public struct MedicationItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var dosage: String
    public var route: MedicationRoute
    public var frequency: MedicationFrequency
    public var scheduleTimes: [ScheduledClockTime]
    public var prescriber: String
    public var pharmacy: String
    public var refillsRemaining: Int
    public var pillsRemaining: Int
    public var startDate: Date
    public var endDate: Date?
    public var isActive: Bool
    public var isCriticalForEmergency: Bool
    public var interactionNotes: String
    public var instructions: String
    public var reminderEnabled: Bool
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        name: String,
        dosage: String,
        route: MedicationRoute = .oral,
        frequency: MedicationFrequency = .onceDaily,
        scheduleTimes: [ScheduledClockTime] = [ScheduledClockTime(hour: 8, minute: 0)],
        prescriber: String = "",
        pharmacy: String = "",
        refillsRemaining: Int = 0,
        pillsRemaining: Int = 30,
        startDate: Date = Date(),
        endDate: Date? = nil,
        isActive: Bool = true,
        isCriticalForEmergency: Bool = false,
        interactionNotes: String = "",
        instructions: String = "",
        reminderEnabled: Bool = true,
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.name = name
        self.dosage = dosage
        self.route = route
        self.frequency = frequency
        self.scheduleTimes = scheduleTimes
        self.prescriber = prescriber
        self.pharmacy = pharmacy
        self.refillsRemaining = max(0, refillsRemaining)
        self.pillsRemaining = max(0, pillsRemaining)
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = isActive
        self.isCriticalForEmergency = isCriticalForEmergency
        self.interactionNotes = interactionNotes
        self.instructions = instructions
        self.reminderEnabled = reminderEnabled
        self.source = source
    }

    public var needsRefillSoon: Bool {
        guard isActive, frequency.expectedDailyDoses > 0 else { return false }
        let daysLeft = Double(pillsRemaining) / frequency.expectedDailyDoses
        return daysLeft <= 7.0
    }

    public var fingerprint: String {
        "med|\(name.lowercased())|\(dosage.lowercased())|\(route.rawValue)|\(frequency.rawValue)"
    }
}

public enum DoseStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case taken, skipped, late
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public struct MedicationDoseLog: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var medicationID: UUID
    public var medicationName: String
    public var scheduledTime: Date
    public var loggedTime: Date
    public var status: DoseStatus
    public var notes: String

    public init(
        id: UUID = UUID(),
        medicationID: UUID,
        medicationName: String,
        scheduledTime: Date = Date(),
        loggedTime: Date = Date(),
        status: DoseStatus = .taken,
        notes: String = ""
    ) {
        self.id = id
        self.medicationID = medicationID
        self.medicationName = medicationName
        self.scheduledTime = scheduledTime
        self.loggedTime = loggedTime
        self.status = status
        self.notes = notes
    }
}

// MARK: - Allergies & Immunizations

public enum AllergyCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case medication, food, environmental, other
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public enum AllergySeverity: String, Codable, CaseIterable, Identifiable, Sendable {
    case mild, moderate, severe, anaphylaxis
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
    public var isCritical: Bool { self == .severe || self == .anaphylaxis }
}

public struct AllergyRecord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var substance: String
    public var category: AllergyCategory
    public var severity: AllergySeverity
    public var reaction: String
    public var onsetDate: Date?
    public var notes: String
    public var isActive: Bool
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        substance: String,
        category: AllergyCategory = .medication,
        severity: AllergySeverity = .moderate,
        reaction: String = "",
        onsetDate: Date? = nil,
        notes: String = "",
        isActive: Bool = true,
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.substance = substance
        self.category = category
        self.severity = severity
        self.reaction = reaction
        self.onsetDate = onsetDate
        self.notes = notes
        self.isActive = isActive
        self.source = source
    }

    public var fingerprint: String {
        "allergy|\(substance.lowercased())|\(category.rawValue)|\(severity.rawValue)"
    }
}

public struct ImmunizationRecord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var vaccineName: String
    public var cvxCode: String
    public var lotNumber: String
    public var doseNumber: Int
    public var administeredDate: Date
    public var nextDueDate: Date?
    public var provider: String
    public var site: String
    public var notes: String
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        vaccineName: String,
        cvxCode: String = "",
        lotNumber: String = "",
        doseNumber: Int = 1,
        administeredDate: Date = Date(),
        nextDueDate: Date? = nil,
        provider: String = "",
        site: String = "",
        notes: String = "",
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.vaccineName = vaccineName
        self.cvxCode = cvxCode
        self.lotNumber = lotNumber
        self.doseNumber = max(1, doseNumber)
        self.administeredDate = administeredDate
        self.nextDueDate = nextDueDate
        self.provider = provider
        self.site = site
        self.notes = notes
        self.source = source
    }

    public var fingerprint: String {
        let day = Int(administeredDate.timeIntervalSince1970 / 86400)
        return "imm|\(vaccineName.lowercased())|\(doseNumber)|\(day)"
    }
}

// MARK: - Appointments, Providers & Emergency Profile

public struct CareProvider: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var specialty: String
    public var clinicName: String
    public var phone: String
    public var address: String
    public var portalURL: String
    public var notes: String

    public init(
        id: UUID = UUID(),
        name: String,
        specialty: String = "",
        clinicName: String = "",
        phone: String = "",
        address: String = "",
        portalURL: String = "",
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.specialty = specialty
        self.clinicName = clinicName
        self.phone = phone
        self.address = address
        self.portalURL = portalURL
        self.notes = notes
    }
}

public struct ChecklistItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var text: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), text: String, isCompleted: Bool = false) {
        self.id = id
        self.text = text
        self.isCompleted = isCompleted
    }
}

public struct AppointmentItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var providerID: UUID?
    public var providerName: String
    public var specialty: String
    public var location: String
    public var date: Date
    public var durationMinutes: Int
    public var preparationChecklist: [ChecklistItem]
    public var visitNotes: String
    public var calendarEventIdentifier: String?
    public var reminderEnabled: Bool
    public var source: DataSourceAttribution

    public init(
        id: UUID = UUID(),
        title: String,
        providerID: UUID? = nil,
        providerName: String = "",
        specialty: String = "",
        location: String = "",
        date: Date = Date().addingTimeInterval(86400),
        durationMinutes: Int = 30,
        preparationChecklist: [ChecklistItem] = [],
        visitNotes: String = "",
        calendarEventIdentifier: String? = nil,
        reminderEnabled: Bool = true,
        source: DataSourceAttribution = .userEntered(enteredAt: Date())
    ) {
        self.id = id
        self.title = title
        self.providerID = providerID
        self.providerName = providerName
        self.specialty = specialty
        self.location = location
        self.date = date
        self.durationMinutes = max(5, durationMinutes)
        self.preparationChecklist = preparationChecklist
        self.visitNotes = visitNotes
        self.calendarEventIdentifier = calendarEventIdentifier
        self.reminderEnabled = reminderEnabled
        self.source = source
    }
}

public struct EmergencyContact: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var relationship: String
    public var phone: String
    public var isPrimary: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        relationship: String,
        phone: String,
        isPrimary: Bool = false
    ) {
        self.id = id
        self.name = name
        self.relationship = relationship
        self.phone = phone
        self.isPrimary = isPrimary
    }
}

public struct EmergencyMedicalProfile: Codable, Hashable, Sendable {
    public var fullName: String
    public var dateOfBirth: Date?
    public var bloodType: String
    public var organDonor: Bool
    public var heightCM: Double?
    public var weightKG: Double?
    public var medicalConditions: [String]
    public var additionalCriticalNotes: String
    public var contacts: [EmergencyContact]
    public var primaryPhysician: String
    public var primaryPhysicianPhone: String
    public var updatedAt: Date

    public init(
        fullName: String = "",
        dateOfBirth: Date? = nil,
        bloodType: String = "Unknown",
        organDonor: Bool = false,
        heightCM: Double? = nil,
        weightKG: Double? = nil,
        medicalConditions: [String] = [],
        additionalCriticalNotes: String = "",
        contacts: [EmergencyContact] = [],
        primaryPhysician: String = "",
        primaryPhysicianPhone: String = "",
        updatedAt: Date = Date()
    ) {
        self.fullName = fullName
        self.dateOfBirth = dateOfBirth
        self.bloodType = bloodType
        self.organDonor = organDonor
        self.heightCM = heightCM
        self.weightKG = weightKG
        self.medicalConditions = medicalConditions
        self.additionalCriticalNotes = additionalCriticalNotes
        self.contacts = contacts
        self.primaryPhysician = primaryPhysician
        self.primaryPhysicianPhone = primaryPhysicianPhone
        self.updatedAt = updatedAt
    }

    public var isConfigured: Bool {
        !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        bloodType != "Unknown" ||
        !contacts.isEmpty ||
        !medicalConditions.isEmpty
    }
}
