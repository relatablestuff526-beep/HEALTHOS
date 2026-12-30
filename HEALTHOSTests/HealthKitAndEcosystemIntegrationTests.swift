import XCTest
@testable import HEALTHOS

@MainActor
final class HealthKitAndEcosystemIntegrationTests: XCTestCase {

    func testHealthKitSyncGrantedEmptyDeniedPartialAndInterrupted() async {
        // 1. Granted with records + duplicate protection on re-sync
        let hk = MockHealthKitService()
        hk.permissionState = .authorized
        let now = Date()
        hk.fetchResult = HealthKitSyncResult(
            vitals: [
                VitalSample(kind: .heartRate, value: 66, timestamp: now, source: .healthKit(sourceName: "Apple Watch", deviceName: "Watch Series 10")),
                VitalSample(kind: .oxygenSaturation, value: 98, timestamp: now, source: .healthKit(sourceName: "Apple Watch", deviceName: nil))
            ],
            bloodPressureReadings: [BloodPressureReading(systolic: 118, diastolic: 75, timestamp: now, source: .healthKit(sourceName: "Omron", deviceName: nil))],
            workouts: [WorkoutRecord(kind: .running, startDate: now, durationSeconds: 1800, distanceMeters: 5000, activeCalories: 350, source: .healthKit(sourceName: "Apple Watch", deviceName: nil))],
            permissionState: .authorized
        )

        let (store, dir) = TestFactory.makeStore(healthKit: hk)
        defer { try? FileManager.default.removeItem(at: dir) }

        await store.requestHealthKitAuthorizationAndSync()
        XCTAssertEqual(store.healthKitPermissionState, .authorized)
        XCTAssertTrue(hk.backgroundDeliveryEnabled)
        XCTAssertEqual(store.snapshot.vitals.count, 2)
        XCTAssertEqual(store.snapshot.bloodPressureReadings.count, 1)
        XCTAssertEqual(store.snapshot.workouts.count, 1)

        // Second sync skips duplicates
        let second = await store.syncHealthKit()
        XCTAssertEqual(second.added, 0)
        XCTAssertEqual(second.duplicates, 4)

        // 2. Empty HealthKit results handled cleanly
        hk.fetchResult = HealthKitSyncResult(permissionState: .partiallyAuthorized)
        let emptySync = await store.syncHealthKit()
        XCTAssertEqual(emptySync.added, 0)
        XCTAssertEqual(store.healthKitPermissionState, .partiallyAuthorized)
        XCTAssertNil(store.lastErrorMessage)

        // 3. Interrupted query surfaces error without corrupting existing store
        hk.fetchError = HealthKitServiceError.queryInterrupted("Device locked")
        let interrupted = await store.syncHealthKit()
        XCTAssertEqual(interrupted.added, 0)
        XCTAssertNotNil(store.lastErrorMessage)
        XCTAssertEqual(store.snapshot.vitals.count, 2, "Existing data must remain intact")

        // 4. Permission denied handled cleanly
        hk.authError = HealthKitServiceError.permissionDenied
        hk.permissionState = .denied
        await store.requestHealthKitAuthorizationAndSync()
        XCTAssertEqual(store.healthKitPermissionState, .denied)
        XCTAssertTrue(store.lastErrorMessage?.contains("denied") ?? false)
    }

    func testPDFImportOCRAndEncryptedDocumentRetrieval() async throws {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let pdfData = AppleDocumentOCRService.renderTextToPDF(
            title: "Cardiology Consult",
            body: "Sinus rhythm normal. Recommend continuing aerobic exercise 150 minutes weekly."
        )
        let record = try await store.importDocumentWithOCR(
            data: pdfData,
            fileName: "cardiology-note.pdf",
            isPDF: true,
            title: "Cardiology Consult",
            category: .visitSummary
        )

        XCTAssertTrue(record.ocrExtractedText.contains("Cardiology Consult"))
        XCTAssertTrue(record.ocrExtractedText.contains("Sinus rhythm"))
        let storedFileName = try XCTUnwrap(record.attachmentFileName)
        XCTAssertEqual(store.snapshot.medicalRecords.first?.attachmentFileName, storedFileName)

        let decrypted = try store.storage.loadDocument(storedFileName: storedFileName)
        XCTAssertEqual(decrypted, pdfData)
    }

    func testEducationalSampleDataClearsWithoutTouchingPersonalRecords() {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        // Add personal record
        store.addBloodPressure(BloodPressureReading(systolic: 115, diastolic: 72, notes: "Personal cuff"))
        XCTAssertEqual(store.snapshot.bloodPressureReadings.count, 1)

        // Enable educational sample
        store.enableEducationalSampleData()
        XCTAssertTrue(store.snapshot.educationalSampleEnabled)
        XCTAssertGreaterThan(store.snapshot.bloodPressureReadings.count, 1)
        XCTAssertTrue(store.snapshot.vitals.allSatisfy { $0.source.isSample })

        // Clear sample data -> personal BP preserved!
        store.clearEducationalSampleData()
        XCTAssertFalse(store.snapshot.educationalSampleEnabled)
        XCTAssertEqual(store.snapshot.bloodPressureReadings.count, 1)
        XCTAssertEqual(store.snapshot.bloodPressureReadings.first?.notes, "Personal cuff")
        XCTAssertTrue(store.snapshot.vitals.isEmpty)
    }
}
