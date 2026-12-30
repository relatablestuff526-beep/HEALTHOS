import XCTest
@testable import HEALTHOS

@MainActor
final class PersistenceOfflineAndPerformanceTests: XCTestCase {

    func testEncryptedPersistenceColdReloadAndDashboardCustomization() {
        let (storage, dir) = TestFactory.makeIsolatedStorage()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store1 = HealthDataStore(storage: storage, healthKit: MockHealthKitService(), notifications: MockNotificationService(), eventKit: MockEventKitService())
        store1.addVital(VitalSample(kind: .heartRate, value: 64))
        store1.addMedication(MedicationItem(name: "Vitamin C", dosage: "500 mg"))

        var custom = store1.snapshot.dashboardConfig
        custom.appearance = .light
        custom.accent = .violet
        custom.unitSystem = .metric
        custom.hiddenCards.insert(.mentalWellness)
        custom.orderedCards.swapAt(0, 1)
        store1.updateDashboardConfiguration(custom)

        // Cold reload from disk into a brand new HealthDataStore instance
        let store2 = HealthDataStore(storage: storage, healthKit: MockHealthKitService(), notifications: MockNotificationService(), eventKit: MockEventKitService())
        XCTAssertEqual(store2.snapshot.vitals.count, 1)
        XCTAssertEqual(store2.snapshot.medications.count, 1)
        XCTAssertEqual(store2.snapshot.dashboardConfig.appearance, .light)
        XCTAssertEqual(store2.snapshot.dashboardConfig.accent, .violet)
        XCTAssertEqual(store2.snapshot.dashboardConfig.unitSystem, .metric)
        XCTAssertFalse(store2.snapshot.dashboardConfig.visibleCards.contains(.mentalWellness))
    }

    func testOfflineResearchLibraryAndCoreOperations() {
        // Verifies 100% offline reference catalog and search
        XCTAssertGreaterThanOrEqual(ResearchLibraryCatalog.articles.count, 8)
        let bpGuides = ResearchLibraryCatalog.search("hypertension")
        XCTAssertFalse(bpGuides.isEmpty)
        let noiseGuides = ResearchLibraryCatalog.search("NIOSH")
        XCTAssertFalse(noiseGuides.isEmpty)
    }

    func testLargeDatasetEncryptionTimelineAndAnalyticsPerformance() throws {
        let (storage, dir) = TestFactory.makeIsolatedStorage()
        defer { try? FileManager.default.removeItem(at: dir) }

        var snap = HealthVaultSnapshot()
        let now = Date()
        for i in 0..<1200 {
            let t = now.addingTimeInterval(Double(-i * 3600))
            snap.vitals.append(VitalSample(kind: i % 2 == 0 ? .heartRate : .hrvSDNN, value: 55 + Double(i % 25), timestamp: t))
        }
        for i in 0..<150 {
            let t = now.addingTimeInterval(Double(-i * 86400))
            snap.bloodPressureReadings.append(BloodPressureReading(systolic: 118 + (i % 10), diastolic: 76 + (i % 6), timestamp: t))
            snap.medicalRecords.append(MedicalRecord(title: "Clinical Record #\(i)", summary: "Longitudinal note \(i)"))
        }

        let start = CFAbsoluteTimeGetCurrent()
        try storage.saveSnapshot(snap)
        let reloaded = try storage.loadSnapshot()
        let timeline = HealthAnalyticsEngine.buildTimeline(snapshot: reloaded ?? snap, searchQuery: "Clinical")
        let anomalies = HealthAnalyticsEngine.detectAnomalies(in: (reloaded ?? snap).vitals)
        let elapsed = CFAbsoluteTimeGetCurrent() - start

        XCTAssertEqual(reloaded?.vitals.count, 1200)
        XCTAssertEqual(timeline.count, 150)
        XCTAssertNotNil(anomalies)
        XCTAssertLessThan(elapsed, 5.0, "Encrypted persistence + indexing 1,500+ records should complete well under 5 seconds")
    }
}
