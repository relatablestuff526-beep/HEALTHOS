import XCTest
@testable import HEALTHOS

@MainActor
final class MedicationAndNotificationTests: XCTestCase {

    func testMedicationAdherenceAndRefillWarning() async throws {
        let mockNotif = MockNotificationService()
        let mockEK = MockEventKitService()
        let (store, dir) = TestFactory.makeStore(notifications: mockNotif, eventKit: mockEK)
        defer { try? FileManager.default.removeItem(at: dir) }

        let med = MedicationItem(
            name: "Lisinopril",
            dosage: "10 mg",
            frequency: .onceDaily,
            scheduleTimes: [ScheduledClockTime(hour: 8, minute: 0)],
            pillsRemaining: 5,
            startDate: Calendar.current.date(byAdding: .day, value: -6, to: Date())!,
            reminderEnabled: true
        )
        XCTAssertTrue(med.needsRefillSoon)
        store.addMedication(med)

        // Wait briefly for async notification scheduling task
        try await Task.sleep(nanoseconds: 100_000_000)

        // Default security setting masks PHI in notifications
        let scheduled = await mockNotif.listPendingNotifications()
        XCTAssertEqual(scheduled.count, 1)
        XCTAssertFalse(scheduled[0].body.contains("Lisinopril"), "PHI medication name must not appear in privacy-masked notification")

        // Log taken dose decrements supply; skipped does not
        store.logMedicationDose(medication: med, status: .taken)
        XCTAssertEqual(store.snapshot.medications.first?.pillsRemaining, 4)

        store.logMedicationDose(medication: med, status: .skipped)
        XCTAssertEqual(store.snapshot.medications.first?.pillsRemaining, 4)

        // EventKit Reminders sync succeeds when allowed, throws when denied
        let remID = try await store.eventKit.exportMedicationToReminders(med)
        XCTAssertFalse(remID.isEmpty)

        mockEK.allowReminders = false
        do {
            _ = try await store.eventKit.exportMedicationToReminders(med)
            XCTFail("Expected remindersPermissionDenied")
        } catch let err as EcosystemSyncError {
            XCTAssertEqual(err, .remindersPermissionDenied)
        }
    }

    func testUnmaskedNotificationWhenUserExplicitlyOptsIn() async throws {
        let mockNotif = MockNotificationService()
        let med = MedicationItem(
            name: "Metformin",
            dosage: "500 mg",
            scheduleTimes: [ScheduledClockTime(hour: 9, minute: 30)],
            reminderEnabled: true
        )
        let ids = try await mockNotif.scheduleMedicationReminders(for: med, privacyMasked: false)
        XCTAssertEqual(ids.count, 1)
        let pending = await mockNotif.listPendingNotifications()
        XCTAssertTrue(pending[0].body.contains("Metformin"))
    }
}
