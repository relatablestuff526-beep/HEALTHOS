import Foundation
import SwiftUI

/// Central local-first encrypted health repository managing all 25 HEALTHOS subsystems.
@MainActor
public final class HealthDataStore: ObservableObject {
    @Published public private(set) var snapshot: HealthVaultSnapshot
    @Published public private(set) var isSyncingHealthKit: Bool = false
    @Published public private(set) var lastSyncMessage: String?
    @Published public private(set) var healthKitPermissionState: HealthKitPermissionState = .notDetermined
    @Published public private(set) var lastErrorMessage: String?
    @Published public private(set) var lastImportReport: ImportReport?

    public let storage: EncryptedVaultStorage
    public let healthKit: HealthKitManaging
    public let notifications: NotificationManaging
    public let eventKit: CalendarReminderSyncing
    public let documentOCR: DocumentOCRProcessing
    public let importExport: DataImportExportService
    public let widgetBridge: WidgetBridgeService

    public init(
        storage: EncryptedVaultStorage = EncryptedVaultStorage(),
        healthKit: HealthKitManaging = AppleHealthKitService(),
        notifications: NotificationManaging = LocalNotificationService(),
        eventKit: CalendarReminderSyncing = AppleEventKitService(),
        documentOCR: DocumentOCRProcessing = AppleDocumentOCRService(),
        widgetBridge: WidgetBridgeService = WidgetBridgeService()
    ) {
        self.storage = storage
        self.healthKit = healthKit
        self.notifications = notifications
        self.eventKit = eventKit
        self.documentOCR = documentOCR
        self.importExport = DataImportExportService(storage: storage)
        self.widgetBridge = widgetBridge

        if let loaded = try? storage.loadSnapshot() {
            self.snapshot = loaded
        } else {
            var fresh = HealthVaultSnapshot()
            fresh.auditLog.append(AuditLogEntry(kind: .vaultCreated, category: "Security", summary: "Initialized local AES-256-GCM encrypted vault."))
            self.snapshot = fresh
            try? storage.saveSnapshot(fresh)
        }
        self.healthKitPermissionState = healthKit.currentPermissionState()
        self.widgetBridge.publish(snapshot: self.snapshot)
    }

    // MARK: - Persistence & Audit

    private func commit(auditKind: AuditEventKind? = nil, category: String = "Data", summary: String = "") {
        snapshot.updatedAt = Date()
        if let auditKind {
            snapshot.auditLog.insert(
                AuditLogEntry(kind: auditKind, category: category, summary: HealthLogger.sanitize(summary)),
                at: 0
            )
            if snapshot.auditLog.count > 250 {
                snapshot.auditLog = Array(snapshot.auditLog.prefix(250))
            }
        }
        do {
            try storage.saveSnapshot(snapshot)
            widgetBridge.publish(snapshot: snapshot)
        } catch {
            lastErrorMessage = HealthLogger.shared.sanitizedErrorDescription(error)
            HealthLogger.shared.error("Failed persisting encrypted vault snapshot", category: "storage")
        }
    }

    public func completeOnboarding(enableSampleData: Bool) {
        snapshot.hasCompletedOnboarding = true
        if enableSampleData {
            enableEducationalSampleData()
        } else {
            commit(auditKind: .vaultCreated, category: "Onboarding", summary: "Completed onboarding in clean personal mode.")
        }
    }

    // MARK: - Educational Sample Data (Explicit, Clearly Labeled, Reversible)

    public func enableEducationalSampleData() {
        let demo = SampleDataProvider.generateEducationalDataset()
        let added = mergeSnapshot(demo, replaceSampleOnly: true)
        snapshot.educationalSampleEnabled = true
        if !snapshot.emergencyProfile.isConfigured {
            snapshot.emergencyProfile = demo.emergencyProfile
        }
        commit(auditKind: .sampleDataEnabled, category: "Sample", summary: "Enabled clearly labeled educational sample dataset (\(added) items).")
    }

    public func clearEducationalSampleData() {
        snapshot.vitals.removeAll { $0.source.isSample }
        snapshot.bloodPressureReadings.removeAll { $0.source.isSample }
        snapshot.sleepSessions.removeAll { $0.source.isSample }
        snapshot.medicalRecords.removeAll { $0.source.isSample }
        snapshot.labPanels.removeAll { $0.source.isSample }
        snapshot.medications.removeAll { $0.source.isSample }
        let remainingMedIDs = Set(snapshot.medications.map(\.id))
        snapshot.medicationDoseLogs.removeAll { !remainingMedIDs.contains($0.medicationID) }
        snapshot.allergies.removeAll { $0.source.isSample }
        snapshot.immunizations.removeAll { $0.source.isSample }
        snapshot.appointments.removeAll { $0.source.isSample }
        snapshot.workouts.removeAll { $0.source.isSample }
        snapshot.nutritionEntries.removeAll { $0.source.isSample }
        snapshot.hydrationEntries.removeAll { $0.source.isSample }
        snapshot.moodEntries.removeAll { $0.source.isSample }
        if snapshot.emergencyProfile.fullName.contains("Educational Sample") {
            snapshot.emergencyProfile = EmergencyMedicalProfile()
        }
        snapshot.educationalSampleEnabled = false
        commit(auditKind: .sampleDataCleared, category: "Sample", summary: "Cleared educational sample records while preserving personal records.")
    }

    // MARK: - HealthKit Integration

    public func requestHealthKitAuthorizationAndSync(daysBack: Int = 14) async {
        isSyncingHealthKit = true
        lastErrorMessage = nil
        defer { isSyncingHealthKit = false }

        do {
            let state = try await healthKit.requestAuthorization()
            healthKitPermissionState = state
            await healthKit.enableBackgroundDelivery()
            let result = try await healthKit.fetchRecentData(daysBack: daysBack)
            let stats = ingestHealthKitResult(result)
            lastSyncMessage = "Synced \(stats.added) new HealthKit records (\(stats.duplicates) duplicates skipped)."
            commit(auditKind: .healthKitSync, category: "HealthKit", summary: "HealthKit sync completed: \(stats.added) added, \(stats.duplicates) skipped.")
        } catch {
            healthKitPermissionState = healthKit.currentPermissionState()
            lastErrorMessage = error.localizedDescription
            HealthLogger.shared.warning("HealthKit sync did not succeed", category: "healthkit")
        }
    }

    public func syncHealthKit(daysBack: Int = 14) async -> (added: Int, duplicates: Int) {
        isSyncingHealthKit = true
        lastErrorMessage = nil
        defer { isSyncingHealthKit = false }

        do {
            let result = try await healthKit.fetchRecentData(daysBack: daysBack)
            healthKitPermissionState = result.permissionState
            let stats = ingestHealthKitResult(result)
            if stats.added == 0 && result.totalRecordCount == 0 {
                lastSyncMessage = "HealthKit returned no new records for the selected window."
            } else {
                lastSyncMessage = "Synced \(stats.added) new records from Apple Health (\(stats.duplicates) duplicates skipped)."
            }
            commit(auditKind: .healthKitSync, category: "HealthKit", summary: "HealthKit refresh: \(stats.added) added.")
            return stats
        } catch {
            healthKitPermissionState = healthKit.currentPermissionState()
            lastErrorMessage = error.localizedDescription
            return (0, 0)
        }
    }

    @discardableResult
    public func ingestHealthKitResult(_ result: HealthKitSyncResult) -> (added: Int, duplicates: Int) {
        var added = 0
        var duplicates = 0

        var vitalKeys = Set(snapshot.vitals.map(\.fingerprint))
        for v in result.vitals {
            if vitalKeys.insert(v.fingerprint).inserted {
                snapshot.vitals.append(v)
                added += 1
            } else {
                duplicates += 1
            }
        }

        var bpKeys = Set(snapshot.bloodPressureReadings.map(\.fingerprint))
        for bp in result.bloodPressureReadings {
            if bpKeys.insert(bp.fingerprint).inserted {
                snapshot.bloodPressureReadings.append(bp)
                added += 1
            } else {
                duplicates += 1
            }
        }

        var sleepKeys = Set(snapshot.sleepSessions.map(\.fingerprint))
        for s in result.sleepSessions {
            if sleepKeys.insert(s.fingerprint).inserted {
                snapshot.sleepSessions.append(s)
                added += 1
            } else {
                duplicates += 1
            }
        }

        var workoutKeys = Set(snapshot.workouts.map(\.fingerprint))
        for w in result.workouts {
            if workoutKeys.insert(w.fingerprint).inserted {
                snapshot.workouts.append(w)
                added += 1
            } else {
                duplicates += 1
            }
        }

        return (added, duplicates)
    }

    // MARK: - Vitals, Blood Pressure, Sleep CRUD

    public func addVital(_ sample: VitalSample) {
        snapshot.vitals.insert(sample, at: 0)
        commit(auditKind: .recordAdded, category: "Vitals", summary: "Added vital metric entry (\(sample.kind.rawValue)).")
    }

    public func deleteVital(id: UUID) {
        snapshot.vitals.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Vitals", summary: "Deleted vital metric entry.")
    }

    public func addBloodPressure(_ reading: BloodPressureReading, syncToHealthKit: Bool = false) {
        snapshot.bloodPressureReadings.insert(reading, at: 0)
        commit(auditKind: .recordAdded, category: "BloodPressure", summary: "Added blood pressure reading.")
        if syncToHealthKit {
            Task { try? await healthKit.saveBloodPressure(reading) }
        }
    }

    public func deleteBloodPressure(id: UUID) {
        snapshot.bloodPressureReadings.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "BloodPressure", summary: "Deleted blood pressure reading.")
    }

    public func addSleepSession(_ session: SleepSession) {
        snapshot.sleepSessions.insert(session, at: 0)
        commit(auditKind: .recordAdded, category: "Sleep", summary: "Added sleep session.")
    }

    public func deleteSleepSession(id: UUID) {
        snapshot.sleepSessions.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Sleep", summary: "Deleted sleep session.")
    }

    // MARK: - Medical Records & Encrypted Documents

    @discardableResult
    public func addMedicalRecord(_ record: MedicalRecord, attachmentData: Data? = nil, originalFileName: String? = nil) throws -> MedicalRecord {
        var mutable = record
        if let attachmentData, let originalFileName {
            let stored = try storage.saveDocument(data: attachmentData, fileName: originalFileName)
            mutable.attachmentFileName = stored
        }
        snapshot.medicalRecords.insert(mutable, at: 0)
        commit(auditKind: .recordAdded, category: "MedicalRecords", summary: "Added encrypted medical record (\(record.category.rawValue)).")
        return mutable
    }

    public func updateMedicalRecord(_ record: MedicalRecord) {
        if let idx = snapshot.medicalRecords.firstIndex(where: { $0.id == record.id }) {
            var updated = record
            updated.updatedAt = Date()
            snapshot.medicalRecords[idx] = updated
            commit(auditKind: .recordUpdated, category: "MedicalRecords", summary: "Updated medical record.")
        }
    }

    public func deleteMedicalRecord(id: UUID) {
        if let existing = snapshot.medicalRecords.first(where: { $0.id == id }),
           let stored = existing.attachmentFileName {
            try? storage.deleteDocument(storedFileName: stored)
        }
        snapshot.medicalRecords.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "MedicalRecords", summary: "Deleted medical record and securely wiped attachment.")
    }

    public func importDocumentWithOCR(data: Data, fileName: String, isPDF: Bool, title: String, category: MedicalRecordCategory) async throws -> MedicalRecord {
        let extracted: String
        if isPDF {
            extracted = try documentOCR.extractTextFromPDF(data: data)
        } else {
            extracted = try await documentOCR.extractTextFromImage(data: data)
        }
        let record = MedicalRecord(
            title: title.isEmpty ? fileName : title,
            category: category,
            recordDate: Date(),
            summary: extracted.isEmpty ? "Encrypted attachment stored." : String(extracted.prefix(240)),
            ocrExtractedText: extracted,
            attachmentMIMEType: isPDF ? "application/pdf" : "image/png",
            tags: ["OCR", isPDF ? "PDF" : "Scan"],
            source: .imported(fileName: fileName, importedAt: Date())
        )
        return try addMedicalRecord(record, attachmentData: data, originalFileName: fileName)
    }

    // MARK: - Labs

    public func addLabPanel(_ panel: LabPanel) {
        snapshot.labPanels.insert(panel, at: 0)
        commit(auditKind: .recordAdded, category: "Labs", summary: "Added lab panel with \(panel.biomarkers.count) biomarkers.")
    }

    public func deleteLabPanel(id: UUID) {
        snapshot.labPanels.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Labs", summary: "Deleted lab panel.")
    }

    // MARK: - Medications

    public func addMedication(_ medication: MedicationItem) {
        snapshot.medications.insert(medication, at: 0)
        commit(auditKind: .recordAdded, category: "Medications", summary: "Added medication schedule.")
        if medication.reminderEnabled {
            let masked = snapshot.securitySettings.maskNotificationContent
            Task { _ = try? await notifications.scheduleMedicationReminders(for: medication, privacyMasked: masked) }
        }
    }

    public func updateMedication(_ medication: MedicationItem) {
        if let idx = snapshot.medications.firstIndex(where: { $0.id == medication.id }) {
            snapshot.medications[idx] = medication
            commit(auditKind: .recordUpdated, category: "Medications", summary: "Updated medication record.")
        }
    }

    public func deleteMedication(id: UUID) {
        snapshot.medications.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Medications", summary: "Deleted medication record.")
    }

    public func logMedicationDose(medication: MedicationItem, status: DoseStatus, notes: String = "") {
        let log = MedicationDoseLog(
            medicationID: medication.id,
            medicationName: medication.name,
            scheduledTime: Date(),
            loggedTime: Date(),
            status: status,
            notes: notes
        )
        snapshot.medicationDoseLogs.insert(log, at: 0)
        if status == .taken || status == .late,
           let idx = snapshot.medications.firstIndex(where: { $0.id == medication.id }),
           snapshot.medications[idx].pillsRemaining > 0 {
            snapshot.medications[idx].pillsRemaining -= 1
        }
        commit(auditKind: .recordAdded, category: "Medications", summary: "Logged medication dose (\(status.rawValue)).")
    }

    // MARK: - Allergies, Immunizations, Providers, Appointments, Emergency Profile

    public func addAllergy(_ allergy: AllergyRecord) {
        snapshot.allergies.insert(allergy, at: 0)
        commit(auditKind: .recordAdded, category: "Allergies", summary: "Added allergy record.")
    }

    public func deleteAllergy(id: UUID) {
        snapshot.allergies.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Allergies", summary: "Deleted allergy record.")
    }

    public func addImmunization(_ immunization: ImmunizationRecord) {
        snapshot.immunizations.insert(immunization, at: 0)
        commit(auditKind: .recordAdded, category: "Immunizations", summary: "Added immunization record.")
    }

    public func deleteImmunization(id: UUID) {
        snapshot.immunizations.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Immunizations", summary: "Deleted immunization record.")
    }

    public func addProvider(_ provider: CareProvider) {
        snapshot.providers.insert(provider, at: 0)
        commit(auditKind: .recordAdded, category: "Providers", summary: "Added care team provider.")
    }

    public func deleteProvider(id: UUID) {
        snapshot.providers.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Providers", summary: "Deleted care team provider.")
    }

    public func addAppointment(_ appointment: AppointmentItem) {
        snapshot.appointments.insert(appointment, at: 0)
        commit(auditKind: .recordAdded, category: "Appointments", summary: "Scheduled appointment.")
        if appointment.reminderEnabled {
            let masked = snapshot.securitySettings.maskNotificationContent
            Task { _ = try? await notifications.scheduleAppointmentReminder(for: appointment, minutesBefore: 60, privacyMasked: masked) }
        }
    }

    public func updateAppointment(_ appointment: AppointmentItem) {
        if let idx = snapshot.appointments.firstIndex(where: { $0.id == appointment.id }) {
            snapshot.appointments[idx] = appointment
            commit(auditKind: .recordUpdated, category: "Appointments", summary: "Updated appointment.")
        }
    }

    public func deleteAppointment(id: UUID) {
        snapshot.appointments.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Appointments", summary: "Deleted appointment.")
    }

    public func updateEmergencyProfile(_ profile: EmergencyMedicalProfile) {
        var updated = profile
        updated.updatedAt = Date()
        snapshot.emergencyProfile = updated
        commit(auditKind: .recordUpdated, category: "Emergency", summary: "Updated offline emergency medical profile.")
    }

    // MARK: - Fitness, Nutrition, Hydration, Mental Wellness, Goals

    public func addWorkout(_ workout: WorkoutRecord) {
        snapshot.workouts.insert(workout, at: 0)
        commit(auditKind: .recordAdded, category: "Fitness", summary: "Logged workout session (\(workout.kind.rawValue)).")
    }

    public func deleteWorkout(id: UUID) {
        snapshot.workouts.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Fitness", summary: "Deleted workout session.")
    }

    public func addNutrition(_ entry: NutritionEntry) {
        snapshot.nutritionEntries.insert(entry, at: 0)
        commit(auditKind: .recordAdded, category: "Nutrition", summary: "Logged nutrition entry.")
    }

    public func deleteNutrition(id: UUID) {
        snapshot.nutritionEntries.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Nutrition", summary: "Deleted nutrition entry.")
    }

    public func addHydration(milliliters: Double, beverage: String = "Water", syncToHealthKit: Bool = false) {
        let entry = HydrationEntry(timestamp: Date(), milliliters: milliliters, beverageType: beverage, source: .userEntered(enteredAt: Date()))
        snapshot.hydrationEntries.insert(entry, at: 0)
        commit(auditKind: .recordAdded, category: "Hydration", summary: "Logged hydration intake.")
        if syncToHealthKit {
            Task { try? await healthKit.saveHydration(milliliters: milliliters, date: entry.timestamp) }
        }
    }

    public func deleteHydration(id: UUID) {
        snapshot.hydrationEntries.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Hydration", summary: "Deleted hydration entry.")
    }

    public func addMoodEntry(_ entry: MoodJournalEntry) {
        snapshot.moodEntries.insert(entry, at: 0)
        commit(auditKind: .recordAdded, category: "MentalWellness", summary: "Added encrypted wellness journal entry.")
    }

    public func deleteMoodEntry(id: UUID) {
        snapshot.moodEntries.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "MentalWellness", summary: "Deleted wellness journal entry.")
    }

    public func addGoal(_ goal: HealthGoal) {
        snapshot.goals.insert(goal, at: 0)
        commit(auditKind: .recordAdded, category: "Goals", summary: "Added health goal (\(goal.domain.rawValue)).")
    }

    public func toggleGoalActive(id: UUID) {
        if let idx = snapshot.goals.firstIndex(where: { $0.id == id }) {
            snapshot.goals[idx].isActive.toggle()
            commit(auditKind: .recordUpdated, category: "Goals", summary: "Updated goal state.")
        }
    }

    public func deleteGoal(id: UUID) {
        snapshot.goals.removeAll { $0.id == id }
        commit(auditKind: .recordDeleted, category: "Goals", summary: "Deleted health goal.")
    }

    // MARK: - Research Bookmarks, Dashboard & Security Settings

    public func toggleArticleBookmark(_ articleID: String) {
        if snapshot.bookmarkedArticleIDs.contains(articleID) {
            snapshot.bookmarkedArticleIDs.remove(articleID)
        } else {
            snapshot.bookmarkedArticleIDs.insert(articleID)
        }
        commit(auditKind: nil)
    }

    public func updateDashboardConfiguration(_ config: DashboardConfiguration) {
        snapshot.dashboardConfig = config
        commit(auditKind: .recordUpdated, category: "Dashboard", summary: "Updated dashboard layout and preferences.")
    }

    public func updateSecuritySettings(_ settings: SecuritySettings) {
        snapshot.securitySettings = settings
        commit(auditKind: .permissionUpdated, category: "Security", summary: "Updated privacy and security controls.")
    }

    // MARK: - Validated Imports with Duplicate Detection

    @discardableResult
    public func importCSVData(_ data: Data, fileName: String = "vitals.csv") throws -> ImportReport {
        let parsed = try importExport.parseVitalsCSV(data: data, fileName: fileName)
        var added = 0
        var dupes = 0

        var vitalKeys = Set(snapshot.vitals.map(\.fingerprint))
        for v in parsed.vitals {
            if vitalKeys.insert(v.fingerprint).inserted {
                snapshot.vitals.append(v)
                added += 1
            } else {
                dupes += 1
            }
        }

        var bpKeys = Set(snapshot.bloodPressureReadings.map(\.fingerprint))
        for bp in parsed.bloodPressures {
            if bpKeys.insert(bp.fingerprint).inserted {
                snapshot.bloodPressureReadings.append(bp)
                added += 1
            } else {
                dupes += 1
            }
        }

        let report = ImportReport(
            sourceFormat: "CSV",
            recordsAdded: added,
            duplicatesSkipped: dupes,
            warnings: parsed.report.warnings,
            errors: parsed.report.errors
        )
        lastImportReport = report
        commit(auditKind: .dataImported, category: "Import", summary: "CSV import: \(added) added, \(dupes) duplicates skipped.")
        return report
    }

    @discardableResult
    public func importFHIRData(_ data: Data, fileName: String = "fhir.json") throws -> ImportReport {
        let parsed = try importExport.parseFHIRBundle(data: data, fileName: fileName)
        var added = 0
        var dupes = 0

        var vitalKeys = Set(snapshot.vitals.map(\.fingerprint))
        for v in parsed.vitals {
            if vitalKeys.insert(v.fingerprint).inserted { snapshot.vitals.append(v); added += 1 } else { dupes += 1 }
        }
        var bpKeys = Set(snapshot.bloodPressureReadings.map(\.fingerprint))
        for bp in parsed.bloodPressures {
            if bpKeys.insert(bp.fingerprint).inserted { snapshot.bloodPressureReadings.append(bp); added += 1 } else { dupes += 1 }
        }
        var labKeys = Set(snapshot.labPanels.map(\.fingerprint))
        for l in parsed.labPanels {
            if labKeys.insert(l.fingerprint).inserted { snapshot.labPanels.append(l); added += 1 } else { dupes += 1 }
        }
        var medKeys = Set(snapshot.medications.map(\.fingerprint))
        for m in parsed.medications {
            if medKeys.insert(m.fingerprint).inserted { snapshot.medications.append(m); added += 1 } else { dupes += 1 }
        }
        var allergyKeys = Set(snapshot.allergies.map(\.fingerprint))
        for a in parsed.allergies {
            if allergyKeys.insert(a.fingerprint).inserted { snapshot.allergies.append(a); added += 1 } else { dupes += 1 }
        }
        var immKeys = Set(snapshot.immunizations.map(\.fingerprint))
        for i in parsed.immunizations {
            if immKeys.insert(i.fingerprint).inserted { snapshot.immunizations.append(i); added += 1 } else { dupes += 1 }
        }

        let report = ImportReport(
            sourceFormat: "HL7 FHIR R4",
            recordsAdded: added,
            duplicatesSkipped: dupes,
            warnings: parsed.report.warnings,
            errors: parsed.report.errors
        )
        lastImportReport = report
        commit(auditKind: .dataImported, category: "Import", summary: "FHIR import: \(added) added, \(dupes) duplicates skipped.")
        return report
    }

    @discardableResult
    public func restoreFromBackupData(_ data: Data, passphrase: String? = nil) throws -> ImportReport {
        let restored: HealthVaultSnapshot
        if let passphrase, !passphrase.isEmpty {
            restored = try importExport.decodeEncryptedBackup(data: data, passphrase: passphrase)
        } else {
            restored = try importExport.decodeJSONBackup(data: data)
        }
        let added = mergeSnapshot(restored, replaceSampleOnly: false)
        let report = ImportReport(sourceFormat: passphrase == nil ? "JSON Backup" : "Encrypted Backup", recordsAdded: added)
        lastImportReport = report
        commit(auditKind: .dataImported, category: "Backup", summary: "Restored backup archive (\(added) new records merged).")
        return report
    }

    private func mergeSnapshot(_ incoming: HealthVaultSnapshot, replaceSampleOnly: Bool) -> Int {
        if replaceSampleOnly {
            clearEducationalSampleData()
        }
        var added = 0
        func merge<T>(_ target: inout [T], with source: [T], key: (T) -> String) {
            var existing = Set(target.map(key))
            for item in source {
                if existing.insert(key(item)).inserted {
                    target.append(item)
                    added += 1
                }
            }
        }
        merge(&snapshot.vitals, with: incoming.vitals, key: \.fingerprint)
        merge(&snapshot.bloodPressureReadings, with: incoming.bloodPressureReadings, key: \.fingerprint)
        merge(&snapshot.sleepSessions, with: incoming.sleepSessions, key: \.fingerprint)
        merge(&snapshot.medicalRecords, with: incoming.medicalRecords, key: \.fingerprint)
        merge(&snapshot.labPanels, with: incoming.labPanels, key: \.fingerprint)
        merge(&snapshot.medications, with: incoming.medications, key: \.fingerprint)
        merge(&snapshot.medicationDoseLogs, with: incoming.medicationDoseLogs) { $0.id.uuidString }
        merge(&snapshot.allergies, with: incoming.allergies, key: \.fingerprint)
        merge(&snapshot.immunizations, with: incoming.immunizations, key: \.fingerprint)
        merge(&snapshot.providers, with: incoming.providers) { $0.name.lowercased() }
        merge(&snapshot.appointments, with: incoming.appointments) { "\($0.title.lowercased())|\(Int($0.date.timeIntervalSince1970/300))" }
        merge(&snapshot.workouts, with: incoming.workouts, key: \.fingerprint)
        merge(&snapshot.nutritionEntries, with: incoming.nutritionEntries, key: \.fingerprint)
        merge(&snapshot.hydrationEntries, with: incoming.hydrationEntries) { $0.id.uuidString }
        merge(&snapshot.moodEntries, with: incoming.moodEntries, key: \.fingerprint)
        merge(&snapshot.goals, with: incoming.goals) { "\($0.domain.rawValue)|\($0.title.lowercased())" }
        return added
    }

    // MARK: - Secure Complete Wipe

    public func secureWipeAllData() async {
        try? storage.secureWipeAll()
        await notifications.cancelAllNotifications()
        widgetBridge.clearSnapshot()
        var wiped = HealthVaultSnapshot()
        wiped.hasCompletedOnboarding = true
        wiped.auditLog.append(AuditLogEntry(kind: .secureWipe, category: "Security", summary: "Executed complete local secure wipe and key rotation."))
        snapshot = wiped
        try? storage.saveSnapshot(wiped)
    }

    // MARK: - Convenience Queries

    public func vitals(of kind: VitalMetricKind) -> [VitalSample] {
        snapshot.vitals.filter { $0.kind == kind }.sorted { $0.timestamp > $1.timestamp }
    }

    public func todayHydrationML(referenceDate: Date = Date()) -> Double {
        let start = Calendar.current.startOfDay(for: referenceDate)
        return snapshot.hydrationEntries
            .filter { $0.timestamp >= start }
            .reduce(0.0) { $0 + $1.milliliters }
    }

    public func todayCalories(referenceDate: Date = Date()) -> Double {
        let start = Calendar.current.startOfDay(for: referenceDate)
        return snapshot.nutritionEntries
            .filter { $0.timestamp >= start }
            .reduce(0.0) { $0 + $1.calories }
    }

    public func totalRecordCount() -> Int {
        snapshot.vitals.count +
        snapshot.bloodPressureReadings.count +
        snapshot.sleepSessions.count +
        snapshot.medicalRecords.count +
        snapshot.labPanels.count +
        snapshot.medications.count +
        snapshot.allergies.count +
        snapshot.immunizations.count +
        snapshot.appointments.count +
        snapshot.workouts.count +
        snapshot.nutritionEntries.count +
        snapshot.hydrationEntries.count +
        snapshot.moodEntries.count
    }
}
