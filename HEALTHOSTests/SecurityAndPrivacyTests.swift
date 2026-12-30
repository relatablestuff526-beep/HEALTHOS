import XCTest
@testable import HEALTHOS

@MainActor
final class SecurityAndPrivacyTests: XCTestCase {

    func testVaultFileAtRestContainsNoPlaintextPHI() throws {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        store.updateEmergencyProfile(EmergencyMedicalProfile(fullName: "SecretPatientIdentifierXYZ", bloodType: "AB-"))
        store.addAllergy(AllergyRecord(substance: "UniqueAnaphylaxisDrug999", severity: .anaphylaxis, reaction: "Airway swelling"))
        store.addMoodEntry(MoodJournalEntry(moodScore: 6, title: "PrivateTherapyNote777", body: "Confidential journal text"))

        let rawVaultBytes = try Data(contentsOf: store.storage.vaultFileURL)
        let rawString = String(decoding: rawVaultBytes, as: UTF8.self)
        XCTAssertFalse(rawString.contains("SecretPatientIdentifierXYZ"))
        XCTAssertFalse(rawString.contains("UniqueAnaphylaxisDrug999"))
        XCTAssertFalse(rawString.contains("PrivateTherapyNote777"))
    }

    func testBiometricLockAccessBoundariesAndAutoLock() async {
        let mockAuth = MockBiometricAuthenticator()
        let manager = SecurityPrivacyManager(authenticator: mockAuth)
        var settings = SecuritySettings(biometricLockEnabled: true, autoLockSeconds: 30, privacyScreenBlurEnabled: true)

        manager.evaluateInitialLock(settings: settings)
        XCTAssertTrue(manager.isLocked)
        XCTAssertFalse(manager.canAccessProtectedContent(settings: settings))

        // Failed auth keeps vault locked
        mockAuth.nextResult = .failure(.failed("Biometric mismatch"))
        let failedUnlock = await manager.unlock()
        XCTAssertFalse(failedUnlock)
        XCTAssertTrue(manager.isLocked)
        XCTAssertFalse(manager.canAccessProtectedContent(settings: settings))

        // Successful auth unlocks vault
        mockAuth.nextResult = .success(())
        let okUnlock = await manager.unlock()
        XCTAssertTrue(okUnlock)
        XCTAssertFalse(manager.isLocked)
        XCTAssertTrue(manager.canAccessProtectedContent(settings: settings))

        // Background privacy curtain & auto-lock elapsed timer
        let t0 = Date()
        manager.handleSceneBackgrounded(settings: settings, now: t0)
        XCTAssertTrue(manager.isPrivacyCurtainActive)
        manager.handleSceneForegrounded(settings: settings, now: t0.addingTimeInterval(45))
        XCTAssertFalse(manager.isPrivacyCurtainActive)
        XCTAssertTrue(manager.isLocked, "Elapsed background interval > autoLockSeconds must re-lock")

        // When lock disabled, content is accessible
        settings.biometricLockEnabled = false
        XCTAssertTrue(manager.canAccessProtectedContent(settings: settings))
    }

    func testLoggerRedactsPHI() {
        HealthLogger.shared.clearCapturedEntries()
        let raw = "patient: Jane Doe, email jane.doe@example.com, phone (555) 123-4567, BP 142/92 mmHg, dose 25 mg, id 123-45-6789"
        HealthLogger.shared.info(raw, category: "security-test")
        let logged = HealthLogger.shared.capturedEntries.last ?? ""
        XCTAssertFalse(logged.contains("Jane Doe"))
        XCTAssertFalse(logged.contains("jane.doe@example.com"))
        XCTAssertFalse(logged.contains("123-4567"))
        XCTAssertFalse(logged.contains("142/92"))
        XCTAssertFalse(logged.contains("25 mg"))
        XCTAssertFalse(logged.contains("123-45-6789"))
    }

    func testWidgetPrivacyShieldAndSecureWipe() async throws {
        let mockNotif = MockNotificationService()
        let (store, dir) = TestFactory.makeStore(notifications: mockNotif)
        defer { try? FileManager.default.removeItem(at: dir) }

        store.addVital(VitalSample(kind: .heartRate, value: 72))
        let pdfBytes = AppleDocumentOCRService.renderTextToPDF(title: "Sensitive Scan", body: "Confidential attachment")
        try store.addMedicalRecord(MedicalRecord(title: "Scan"), attachmentData: pdfBytes, originalFileName: "scan.pdf")
        XCTAssertEqual(store.storage.storedDocumentCount(), 1)

        // By default widget sharing is disabled -> redacted snapshot
        let redactedWidget = store.widgetBridge.readPublishedSnapshot()
        XCTAssertEqual(redactedWidget?.privacyRedacted, true)
        XCTAssertNil(redactedWidget?.latestHeartRateBPM)

        // Enable widget sharing -> exposes non-PHI summary
        var sec = store.snapshot.securitySettings
        sec.shareSummaryWithWidgets = true
        store.updateSecuritySettings(sec)
        let activeWidget = store.widgetBridge.readPublishedSnapshot()
        XCTAssertEqual(activeWidget?.privacyRedacted, false)
        XCTAssertEqual(activeWidget?.latestHeartRateBPM, 72)

        // Secure wipe erases records, attachments, notifications, and widget snapshot
        await store.secureWipeAllData()
        XCTAssertEqual(store.totalRecordCount(), 0)
        XCTAssertEqual(store.storage.storedDocumentCount(), 0)
        XCTAssertNil(store.widgetBridge.readPublishedSnapshot())
        XCTAssertEqual(store.snapshot.auditLog.first?.kind, .secureWipe)
    }
}
