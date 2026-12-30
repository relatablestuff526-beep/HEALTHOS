import PDFKit
import XCTest
@testable import HEALTHOS

@MainActor
final class ImportExportAndDataIntegrityTests: XCTestCase {

    func testPlainAndEncryptedBackupRoundTripAndTamperDetection() throws {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        store.addBloodPressure(BloodPressureReading(systolic: 121, diastolic: 78, pulse: 63))
        store.addVital(VitalSample(kind: .oxygenSaturation, value: 98.5))

        // Plain JSON export & checksum verification
        let plainData = try store.importExport.exportPlainJSON(snapshot: store.snapshot)
        let decoded = try store.importExport.decodeJSONBackup(data: plainData)
        XCTAssertEqual(decoded.bloodPressureReadings.count, 1)
        XCTAssertEqual(decoded.vitals.count, 1)

        // Tamper checksum test
        var tamperedString = String(data: plainData, encoding: .utf8)!
        tamperedString = tamperedString.replacingOccurrences(of: "121", with: "199")
        XCTAssertThrowsError(try store.importExport.decodeJSONBackup(data: Data(tamperedString.utf8)))

        // Encrypted backup round-trip
        XCTAssertThrowsError(try store.importExport.exportEncryptedBackup(snapshot: store.snapshot, passphrase: "short"))
        let encData = try store.importExport.exportEncryptedBackup(snapshot: store.snapshot, passphrase: "StrongHealthPassphrase!2026")
        let encString = String(data: encData, encoding: .utf8) ?? ""
        XCTAssertFalse(encString.contains("oxygenSaturation"), "Encrypted export must not expose plaintext schema")

        // Wrong passphrase fails
        XCTAssertThrowsError(try store.importExport.decodeEncryptedBackup(data: encData, passphrase: "WrongPassphrase123"))

        // Correct passphrase restores cleanly
        let restored = try store.importExport.decodeEncryptedBackup(data: encData, passphrase: "StrongHealthPassphrase!2026")
        XCTAssertEqual(restored.bloodPressureReadings.first?.systolic, 121)
    }

    func testCSVPartialImportUnitConversionDuplicatesAndDST() throws {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        // Includes:
        // - valid HR with UTC offset
        // - bodyWeight in lb (converted to kg)
        // - bodyTemperature in °F across DST spring-forward timestamp (converted to °C)
        // - valid blood pressure
        // - invalid unit row (rejected with error)
        // - missing value row (rejected with error)
        let csv = """
        timestamp,metric,value,unit,notes
        2026-03-08T01:30:00-05:00,heartRate,68,bpm,Pre-DST
        2026-03-08T03:30:00-04:00,bodyTemperature,98.6,°F,Post-DST
        2026-03-09T08:00:00Z,bodyWeight,154.32,lb,Scale reading
        2026-03-09T08:15:00Z,bloodPressure,118/76,mmHg,Seated
        2026-03-09T08:30:00Z,heartRate,72,invalidUnit,Bad unit
        2026-03-09T08:45:00Z,heartRate,,bpm,Missing value
        """

        let report1 = try store.importCSVData(Data(csv.utf8), fileName: "mixed.csv")
        XCTAssertEqual(report1.recordsAdded, 4, "Valid rows must be preserved during partial import")
        XCTAssertEqual(report1.errors.count, 2, "Invalid rows must be reported transparently")
        XCTAssertGreaterThanOrEqual(report1.warnings.count, 2, "Unit conversions should emit warnings")

        let weight = store.vitals(of: .bodyWeight).first
        XCTAssertEqual(weight?.value ?? 0, 70.0, accuracy: 0.1)
        let temp = store.vitals(of: .bodyTemperature).first
        XCTAssertEqual(temp?.value ?? 0, 37.0, accuracy: 0.1)

        // Repeated import skips all 4 duplicates cleanly
        let report2 = try store.importCSVData(Data(csv.utf8), fileName: "mixed.csv")
        XCTAssertEqual(report2.recordsAdded, 0)
        XCTAssertEqual(report2.duplicatesSkipped, 4)
    }

    func testFHIRBundleImportAndDuplicatePrevention() throws {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fhirJSON = """
        {
          "resourceType": "Bundle",
          "type": "collection",
          "entry": [
            {
              "resource": {
                "resourceType": "Observation",
                "effectiveDateTime": "2026-05-01T09:00:00Z",
                "code": { "coding": [{ "code": "85354-9", "display": "Blood Pressure" }] },
                "component": [
                  { "code": { "coding": [{ "code": "8480-6" }] }, "valueQuantity": { "value": 122, "unit": "mmHg" } },
                  { "code": { "coding": [{ "code": "8462-4" }] }, "valueQuantity": { "value": 79, "unit": "mmHg" } }
                ]
              }
            },
            {
              "resource": {
                "resourceType": "Observation",
                "effectiveDateTime": "2026-05-01T09:05:00Z",
                "code": { "coding": [{ "code": "8867-4", "display": "Heart rate" }] },
                "valueQuantity": { "value": 64, "unit": "bpm" }
              }
            },
            {
              "resource": {
                "resourceType": "Observation",
                "effectiveDateTime": "2026-05-01T09:10:00Z",
                "code": { "text": "HbA1c", "coding": [{ "code": "4548-4" }] },
                "valueQuantity": { "value": 5.3, "unit": "%" },
                "referenceRange": [{ "low": { "value": 4.0 }, "high": { "value": 5.6 } }]
              }
            },
            {
              "resource": {
                "resourceType": "MedicationRequest",
                "medicationCodeableConcept": { "text": "Atorvastatin 20 mg" },
                "dosageInstruction": [{ "text": "Take 1 tablet daily" }]
              }
            },
            {
              "resource": {
                "resourceType": "AllergyIntolerance",
                "criticality": "high",
                "code": { "text": "Sulfa Drugs" },
                "reaction": [{ "description": "Rash" }]
              }
            },
            {
              "resource": {
                "resourceType": "Immunization",
                "vaccineCode": { "text": "COVID-19 mRNA" },
                "occurrenceDateTime": "2026-01-15T10:00:00Z",
                "lotNumber": "LOT991"
              }
            }
          ]
        }
        """

        let r1 = try store.importFHIRData(Data(fhirJSON.utf8), fileName: "hospital-fhir.json")
        XCTAssertEqual(r1.recordsAdded, 6)
        XCTAssertEqual(store.snapshot.bloodPressureReadings.count, 1)
        XCTAssertEqual(store.snapshot.labPanels.count, 1)
        XCTAssertEqual(store.snapshot.medications.count, 1)
        XCTAssertEqual(store.snapshot.allergies.count, 1)
        XCTAssertEqual(store.snapshot.immunizations.count, 1)

        // Re-import detects duplicates
        let r2 = try store.importFHIRData(Data(fhirJSON.utf8), fileName: "hospital-fhir.json")
        XCTAssertEqual(r2.recordsAdded, 0)
        XCTAssertEqual(r2.duplicatesSkipped, 6)

        // Corrupted JSON rejected cleanly
        XCTAssertThrowsError(try store.importFHIRData(Data("{not valid json".utf8)))
    }

    func testClinicalSummaryPDFGenerationIsValidPDF() {
        let (store, dir) = TestFactory.makeStore()
        defer { try? FileManager.default.removeItem(at: dir) }

        store.enableEducationalSampleData()
        let pdfData = store.importExport.generateClinicalSummaryPDF(snapshot: store.snapshot)
        XCTAssertGreaterThan(pdfData.count, 1000)
        let pdfDoc = PDFDocument(data: pdfData)
        XCTAssertNotNil(pdfDoc)
        XCTAssertGreaterThanOrEqual(pdfDoc?.pageCount ?? 0, 1)
    }
}
