import Foundation
@testable import HEALTHOS

// MARK: - Isolated Test Storage Helper

enum TestFactory {
    static func makeIsolatedStorage() -> (EncryptedVaultStorage, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HEALTHOS_Tests_\(UUID().uuidString)", isDirectory: true)
        let storage = EncryptedVaultStorage(baseDirectory: dir, keyProvider: EphemeralVaultKeyProvider())
        return (storage, dir)
    }

    @MainActor
    static func makeStore(
        healthKit: HealthKitManaging = MockHealthKitService(),
        notifications: NotificationManaging = MockNotificationService(),
        eventKit: CalendarReminderSyncing = MockEventKitService(),
        documentOCR: DocumentOCRProcessing = AppleDocumentOCRService()
    ) -> (HealthDataStore, URL) {
        let (storage, dir) = makeIsolatedStorage()
        let widgetSuite = "group.com.healthos.tests.\(UUID().uuidString)"
        let store = HealthDataStore(
            storage: storage,
            healthKit: healthKit,
            notifications: notifications,
            eventKit: eventKit,
            documentOCR: documentOCR,
            widgetBridge: WidgetBridgeService(suiteName: widgetSuite)
        )
        return (store, dir)
    }
}

// MARK: - Mock Services

final class MockHealthKitService: HealthKitManaging, @unchecked Sendable {
    var isHealthDataAvailable: Bool = true
    var permissionState: HealthKitPermissionState = .authorized
    var authError: Error?
    var fetchError: Error?
    var fetchResult: HealthKitSyncResult = HealthKitSyncResult()
    var savedBloodPressures: [BloodPressureReading] = []
    var savedHydrations: [Double] = []
    var backgroundDeliveryEnabled = false

    func currentPermissionState() -> HealthKitPermissionState { permissionState }

    func requestAuthorization() async throws -> HealthKitPermissionState {
        if let authError { throw authError }
        return permissionState
    }

    func fetchRecentData(daysBack: Int) async throws -> HealthKitSyncResult {
        if let fetchError { throw fetchError }
        return fetchResult
    }

    func saveBloodPressure(_ reading: BloodPressureReading) async throws {
        savedBloodPressures.append(reading)
    }

    func saveHydration(milliliters: Double, date: Date) async throws {
        savedHydrations.append(milliliters)
    }

    func enableBackgroundDelivery() async {
        backgroundDeliveryEnabled = true
    }
}

final class MockBiometricAuthenticator: BiometricAuthenticating, @unchecked Sendable {
    var kind: BiometryKind = .faceID
    var nextResult: Result<Void, SecurityAuthError> = .success(())

    func availableBiometry() -> BiometryKind { kind }
    func authenticate(reason: String) async -> Result<Void, SecurityAuthError> { nextResult }
}

final class MockNotificationService: NotificationManaging, @unchecked Sendable {
    var state: NotificationAuthState = .authorized
    var scheduled: [ScheduledNotificationInfo] = []

    func authorizationState() async -> NotificationAuthState { state }
    func requestAuthorization() async throws -> Bool { state == .authorized }

    func scheduleMedicationReminders(for medication: MedicationItem, privacyMasked: Bool) async throws -> [String] {
        guard medication.isActive, medication.reminderEnabled else { return [] }
        var ids: [String] = []
        for t in medication.scheduleTimes {
            let id = "mock.med.\(medication.id.uuidString).\(t.hour).\(t.minute)"
            let title = privacyMasked ? "HEALTHOS Reminder" : "Medication Reminder"
            let body = privacyMasked
                ? "Scheduled medication check-in. Open HEALTHOS to view details."
                : "\(medication.name) (\(medication.dosage)) scheduled at \(t.formatted)."
            scheduled.append(ScheduledNotificationInfo(id: id, title: title, body: body, category: "MEDICATION", nextTriggerDescription: t.formatted))
            ids.append(id)
        }
        return ids
    }

    func scheduleAppointmentReminder(for appointment: AppointmentItem, minutesBefore: Int, privacyMasked: Bool) async throws -> String {
        let id = "mock.appt.\(appointment.id.uuidString)"
        let title = privacyMasked ? "Upcoming Health Event" : appointment.title
        let body = privacyMasked ? "You have a scheduled health appointment." : appointment.providerName
        scheduled.append(ScheduledNotificationInfo(id: id, title: title, body: body, category: "APPOINTMENT", nextTriggerDescription: "Scheduled"))
        return id
    }

    func scheduleHydrationReminder(hour: Int, minute: Int) async throws -> String {
        let id = "mock.hydration.\(hour).\(minute)"
        scheduled.append(ScheduledNotificationInfo(id: id, title: "Hydration Check-In", body: "Log water", category: "HYDRATION", nextTriggerDescription: "\(hour):\(minute)"))
        return id
    }

    func listPendingNotifications() async -> [ScheduledNotificationInfo] { scheduled }
    func cancelNotifications(withIdentifiers ids: [String]) async { scheduled.removeAll { ids.contains($0.id) } }
    func cancelAllNotifications() async { scheduled.removeAll() }
}

final class MockEventKitService: CalendarReminderSyncing, @unchecked Sendable {
    var allowCalendar = true
    var allowReminders = true
    var exportedAppointments: [AppointmentItem] = []
    var exportedMedications: [MedicationItem] = []

    func calendarAccessGranted() -> Bool { allowCalendar }
    func remindersAccessGranted() -> Bool { allowReminders }

    func exportAppointmentToCalendar(_ appointment: AppointmentItem) async throws -> String {
        guard allowCalendar else { throw EcosystemSyncError.calendarPermissionDenied }
        exportedAppointments.append(appointment)
        return "cal-event-\(appointment.id.uuidString)"
    }

    func exportMedicationToReminders(_ medication: MedicationItem) async throws -> String {
        guard allowReminders else { throw EcosystemSyncError.remindersPermissionDenied }
        exportedMedications.append(medication)
        return "rem-\(medication.id.uuidString)"
    }
}
