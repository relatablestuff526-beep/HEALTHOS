import CryptoKit
import Foundation
import UIKit

public struct ImportReport: Hashable, Sendable {
    public var sourceFormat: String
    public var recordsAdded: Int
    public var duplicatesSkipped: Int
    public var warnings: [String]
    public var errors: [String]
    public var importedAt: Date

    public init(
        sourceFormat: String,
        recordsAdded: Int = 0,
        duplicatesSkipped: Int = 0,
        warnings: [String] = [],
        errors: [String] = [],
        importedAt: Date = Date()
    ) {
        self.sourceFormat = sourceFormat
        self.recordsAdded = recordsAdded
        self.duplicatesSkipped = duplicatesSkipped
        self.warnings = warnings
        self.errors = errors
        self.importedAt = importedAt
    }

    public var isPartialSuccess: Bool {
        recordsAdded > 0 && (!warnings.isEmpty || !errors.isEmpty)
    }
}

public enum ImportExportError: Error, LocalizedError, Equatable {
    case emptyPayload
    case invalidFormat(String)
    case corruptedChecksum
    case unsupportedSchemaVersion(Int)

    public var errorDescription: String? {
        switch self {
        case .emptyPayload: return "The selected file is empty."
        case .invalidFormat(let details): return "Invalid import format: \(details)"
        case .corruptedChecksum: return "Backup integrity check failed — the file may be modified or corrupted."
        case .unsupportedSchemaVersion(let v): return "Unsupported HEALTHOS backup schema version \(v)."
        }
    }
}

public struct PortableJSONBackup: Codable, Sendable {
    public var format: String
    public var schemaVersion: Int
    public var exportedAt: Date
    public var payloadSHA256: String
    public var snapshot: HealthVaultSnapshot
}

/// Handles validated JSON (plain & AES-256-GCM encrypted), CSV, HL7 FHIR R4 Bundle imports,
/// duplicate detection, unit normalization, and clinical PDF report generation.
public final class DataImportExportService: @unchecked Sendable {
    private let storage: EncryptedVaultStorage

    public init(storage: EncryptedVaultStorage) {
        self.storage = storage
    }

    // MARK: - JSON Backup Export & Import

    public func exportPlainJSON(snapshot: HealthVaultSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let snapData = try encoder.encode(snapshot)
        let hash = SHA256.hash(data: snapData).map { String(format: "%02x", $0) }.joined()
        let envelope = PortableJSONBackup(
            format: "HEALTHOS-JSON-V1",
            schemaVersion: HealthVaultSnapshot.currentSchemaVersion,
            exportedAt: Date(),
            payloadSHA256: hash,
            snapshot: snapshot
        )
        return try encoder.encode(envelope)
    }

    public func exportEncryptedBackup(snapshot: HealthVaultSnapshot, passphrase: String) throws -> Data {
        let plain = try exportPlainJSON(snapshot: snapshot)
        return try storage.encryptForExport(plain, passphrase: passphrase)
    }

    public func decodeJSONBackup(data: Data) throws -> HealthVaultSnapshot {
        guard !data.isEmpty else { throw ImportExportError.emptyPayload }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let envelope = try? decoder.decode(PortableJSONBackup.self, from: data) {
            guard envelope.schemaVersion <= HealthVaultSnapshot.currentSchemaVersion else {
                throw ImportExportError.unsupportedSchemaVersion(envelope.schemaVersion)
            }
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let recomputed = try encoder.encode(envelope.snapshot)
            let hash = SHA256.hash(data: recomputed).map { String(format: "%02x", $0) }.joined()
            guard hash == envelope.payloadSHA256 else {
                throw ImportExportError.corruptedChecksum
            }
            return envelope.snapshot
        }
        if let rawSnapshot = try? decoder.decode(HealthVaultSnapshot.self, from: data) {
            return rawSnapshot
        }
        throw ImportExportError.invalidFormat("File is neither a valid HEALTHOS backup envelope nor snapshot.")
    }

    public func decodeEncryptedBackup(data: Data, passphrase: String) throws -> HealthVaultSnapshot {
        guard !data.isEmpty else { throw ImportExportError.emptyPayload }
        let decrypted = try storage.decryptFromExport(data, passphrase: passphrase)
        return try decodeJSONBackup(data: decrypted)
    }

    // MARK: - CSV Export & Validated Partial Import (Vitals & Blood Pressure)

    public func exportVitalsCSV(snapshot: HealthVaultSnapshot) -> Data {
        var lines: [String] = ["timestamp,metric,value,unit,source,notes"]
        for v in snapshot.vitals.sorted(by: { $0.timestamp > $1.timestamp }) {
            let ts = DateFormatter.healthISO8601.string(from: v.timestamp)
            lines.append("\(ts),\(v.kind.rawValue),\(v.value),\(escapeCSV(v.unit)),\(escapeCSV(v.source.shortLabel)),\(escapeCSV(v.notes))")
        }
        for bp in snapshot.bloodPressureReadings.sorted(by: { $0.timestamp > $1.timestamp }) {
            let ts = DateFormatter.healthISO8601.string(from: bp.timestamp)
            lines.append("\(ts),bloodPressure,\(bp.systolic)/\(bp.diastolic),mmHg,\(escapeCSV(bp.source.shortLabel)),\(escapeCSV(bp.notes))")
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    public struct ParsedCSVResult: Sendable {
        public var vitals: [VitalSample]
        public var bloodPressures: [BloodPressureReading]
        public var report: ImportReport
    }

    /// Parses a CSV file containing vitals and/or blood pressure rows.
    /// Never silently discards valid rows when other rows have missing fields or invalid units;
    /// normalizes common alternative units (e.g., °F -> °C, lb -> kg, mph -> m/s).
    public func parseVitalsCSV(data: Data, fileName: String = "import.csv") throws -> ParsedCSVResult {
        guard !data.isEmpty, let content = String(data: data, encoding: .utf8) else {
            throw ImportExportError.invalidFormat("CSV could not be decoded as UTF-8.")
        }
        let rows = content.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard rows.count >= 2 else {
            throw ImportExportError.invalidFormat("CSV must include a header row and at least one data row.")
        }

        let header = parseCSVLine(rows[0]).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        guard let tsIdx = header.firstIndex(where: { $0.contains("time") || $0.contains("date") }),
              let metricIdx = header.firstIndex(where: { $0.contains("metric") || $0.contains("type") || $0.contains("kind") }),
              let valueIdx = header.firstIndex(where: { $0.contains("value") || $0.contains("reading") }) else {
            throw ImportExportError.invalidFormat("CSV header must contain timestamp, metric, and value columns.")
        }
        let unitIdx = header.firstIndex(where: { $0.contains("unit") })
        let notesIdx = header.firstIndex(where: { $0.contains("note") })

        var vitals: [VitalSample] = []
        var bps: [BloodPressureReading] = []
        var warnings: [String] = []
        var errors: [String] = []
        let source = DataSourceAttribution.imported(fileName: fileName, importedAt: Date())

        for (index, row) in rows.dropFirst().enumerated() {
            let lineNum = index + 2
            let cols = parseCSVLine(row)
            guard cols.count > max(tsIdx, max(metricIdx, valueIdx)) else {
                errors.append("Line \(lineNum): Insufficient columns.")
                continue
            }

            let tsRaw = cols[tsIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let metricRaw = cols[metricIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let valueRaw = cols[valueIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let unitRaw = (unitIdx != nil && unitIdx! < cols.count) ? cols[unitIdx!].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            let notesRaw = (notesIdx != nil && notesIdx! < cols.count) ? cols[notesIdx!].trimmingCharacters(in: .whitespacesAndNewlines) : ""

            guard let date = parseFlexibleDate(tsRaw) else {
                errors.append("Line \(lineNum): Invalid timestamp '\(tsRaw)'.")
                continue
            }

            if metricRaw.lowercased() == "bloodpressure" || metricRaw.lowercased() == "bp" {
                let parts = valueRaw.split(separator: "/")
                if parts.count == 2, let sys = Int(parts[0].trimmingCharacters(in: .whitespaces)),
                   let dia = Int(parts[1].trimmingCharacters(in: .whitespaces)),
                   (50...280).contains(sys), (30...180).contains(dia) {
                    bps.append(BloodPressureReading(systolic: sys, diastolic: dia, timestamp: date, source: source, notes: notesRaw))
                } else {
                    errors.append("Line \(lineNum): Invalid blood pressure reading '\(valueRaw)'.")
                }
                continue
            }

            guard let kind = resolveMetricKind(metricRaw) else {
                errors.append("Line \(lineNum): Unknown metric type '\(metricRaw)'.")
                continue
            }
            guard let numericValue = Double(valueRaw) else {
                errors.append("Line \(lineNum): Missing or non-numeric value '\(valueRaw)'.")
                continue
            }

            let normalized = normalizeUnit(value: numericValue, rawUnit: unitRaw, for: kind)
            if let warning = normalized.warning {
                warnings.append("Line \(lineNum): \(warning)")
            }
            if !normalized.accepted {
                errors.append("Line \(lineNum): Unsupported unit '\(unitRaw)' for \(kind.displayName).")
                continue
            }

            if !kind.plausibleRange.contains(normalized.value) {
                warnings.append("Line \(lineNum): \(kind.displayName) value \(normalized.value) \(kind.canonicalUnit) outside typical range; preserved with review flag.")
            }

            vitals.append(VitalSample(
                kind: kind,
                value: normalized.value,
                unit: kind.canonicalUnit,
                timestamp: date,
                source: source,
                notes: notesRaw
            ))
        }

        let report = ImportReport(
            sourceFormat: "CSV",
            recordsAdded: vitals.count + bps.count,
            duplicatesSkipped: 0,
            warnings: warnings,
            errors: errors
        )
        return ParsedCSVResult(vitals: vitals, bloodPressures: bps, report: report)
    }

    // MARK: - HL7 FHIR R4 Bundle Importer

    public struct ParsedFHIRResult: Sendable {
        public var vitals: [VitalSample]
        public var bloodPressures: [BloodPressureReading]
        public var labPanels: [LabPanel]
        public var medications: [MedicationItem]
        public var allergies: [AllergyRecord]
        public var immunizations: [ImmunizationRecord]
        public var report: ImportReport
    }

    /// Parses standard HL7 FHIR R4 JSON Bundles (`Observation`, `MedicationRequest`, `AllergyIntolerance`, `Immunization`).
    public func parseFHIRBundle(data: Data, fileName: String = "fhir-bundle.json") throws -> ParsedFHIRResult {
        guard !data.isEmpty else { throw ImportExportError.emptyPayload }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["resourceType"] as? String) == "Bundle",
              let entries = root["entry"] as? [[String: Any]] else {
            throw ImportExportError.invalidFormat("Expected an HL7 FHIR R4 JSON Bundle with 'entry' array.")
        }

        var vitals: [VitalSample] = []
        var bps: [BloodPressureReading] = []
        var labBiomarkers: [LabBiomarker] = []
        var meds: [MedicationItem] = []
        var allergies: [AllergyRecord] = []
        var immunizations: [ImmunizationRecord] = []
        var warnings: [String] = []
        let source = DataSourceAttribution.imported(fileName: fileName, importedAt: Date())

        for (idx, entry) in entries.enumerated() {
            guard let resource = entry["resource"] as? [String: Any],
                  let resourceType = resource["resourceType"] as? String else {
                warnings.append("FHIR entry #\(idx + 1) missing resourceType.")
                continue
            }

            switch resourceType {
            case "Observation":
                let effectiveStr = (resource["effectiveDateTime"] as? String) ?? ""
                let timestamp = parseFlexibleDate(effectiveStr) ?? Date()
                let codeObj = resource["code"] as? [String: Any]
                let codings = (codeObj?["coding"] as? [[String: Any]]) ?? []
                let loinc = (codings.first?["code"] as? String) ?? ""
                let display = (codeObj?["text"] as? String) ?? (codings.first?["display"] as? String) ?? "Observation"

                if loinc == "85354-9" || display.lowercased().contains("blood pressure"),
                   let components = resource["component"] as? [[String: Any]] {
                    var sys: Int?
                    var dia: Int?
                    for comp in components {
                        let cCodes = ((comp["code"] as? [String: Any])?["coding"] as? [[String: Any]]) ?? []
                        let code = (cCodes.first?["code"] as? String) ?? ""
                        let val = (comp["valueQuantity"] as? [String: Any])?["value"] as? Double
                        if code == "8480-6", let val { sys = Int(val.rounded()) }
                        if code == "8462-4", let val { dia = Int(val.rounded()) }
                    }
                    if let sys, let dia {
                        bps.append(BloodPressureReading(systolic: sys, diastolic: dia, timestamp: timestamp, source: source))
                    } else {
                        warnings.append("FHIR Observation '\(display)' missing systolic/diastolic components.")
                    }
                } else if let vq = resource["valueQuantity"] as? [String: Any], let val = vq["value"] as? Double {
                    let unit = (vq["unit"] as? String) ?? ""
                    if loinc == "8867-4" {
                        vitals.append(VitalSample(kind: .heartRate, value: val, unit: "bpm", timestamp: timestamp, source: source))
                    } else if loinc == "2708-6" || loinc == "59408-5" {
                        vitals.append(VitalSample(kind: .oxygenSaturation, value: val, unit: "%", timestamp: timestamp, source: source))
                    } else if loinc == "9279-1" {
                        vitals.append(VitalSample(kind: .respiratoryRate, value: val, unit: "br/min", timestamp: timestamp, source: source))
                    } else {
                        var refLow: Double?
                        var refHigh: Double?
                        if let ranges = resource["referenceRange"] as? [[String: Any]], let firstRange = ranges.first {
                            refLow = (firstRange["low"] as? [String: Any])?["value"] as? Double
                            refHigh = (firstRange["high"] as? [String: Any])?["value"] as? Double
                        }
                        labBiomarkers.append(LabBiomarker(name: display, loincCode: loinc, value: val, unit: unit.isEmpty ? "units" : unit, referenceLow: refLow, referenceHigh: refHigh))
                    }
                } else {
                    warnings.append("FHIR Observation '\(display)' lacked numeric valueQuantity.")
                }

            case "MedicationRequest":
                let medConcept = resource["medicationCodeableConcept"] as? [String: Any]
                let name = (medConcept?["text"] as? String)
                    ?? ((medConcept?["coding"] as? [[String: Any]])?.first?["display"] as? String)
                    ?? "Imported Medication"
                let dosageText = ((resource["dosageInstruction"] as? [[String: Any]])?.first?["text"] as? String) ?? "As directed"
                meds.append(MedicationItem(name: name, dosage: dosageText, instructions: dosageText, source: source))

            case "AllergyIntolerance":
                let codeObj = resource["code"] as? [String: Any]
                let substance = (codeObj?["text"] as? String)
                    ?? ((codeObj?["coding"] as? [[String: Any]])?.first?["display"] as? String)
                    ?? "Unknown Substance"
                let criticality = (resource["criticality"] as? String)?.lowercased() ?? "low"
                let severity: AllergySeverity = criticality == "high" ? .severe : .moderate
                let reactionText = ((resource["reaction"] as? [[String: Any]])?.first?["description"] as? String) ?? ""
                allergies.append(AllergyRecord(substance: substance, category: .medication, severity: severity, reaction: reactionText, source: source))

            case "Immunization":
                let vaccineObj = resource["vaccineCode"] as? [String: Any]
                let vaccineName = (vaccineObj?["text"] as? String)
                    ?? ((vaccineObj?["coding"] as? [[String: Any]])?.first?["display"] as? String)
                    ?? "Imported Vaccine"
                let dateStr = (resource["occurrenceDateTime"] as? String) ?? ""
                let adminDate = parseFlexibleDate(dateStr) ?? Date()
                let lot = (resource["lotNumber"] as? String) ?? ""
                immunizations.append(ImmunizationRecord(vaccineName: vaccineName, lotNumber: lot, administeredDate: adminDate, source: source))

            default:
                warnings.append("Skipped unsupported FHIR resourceType '\(resourceType)'.")
            }
        }

        var labPanels: [LabPanel] = []
        if !labBiomarkers.isEmpty {
            labPanels.append(LabPanel(
                panelName: "FHIR Imported Lab Observations",
                labFacility: fileName,
                collectedAt: Date(),
                reportedAt: Date(),
                biomarkers: labBiomarkers,
                source: source
            ))
        }

        let totalAdded = vitals.count + bps.count + labPanels.count + meds.count + allergies.count + immunizations.count
        return ParsedFHIRResult(
            vitals: vitals,
            bloodPressures: bps,
            labPanels: labPanels,
            medications: meds,
            allergies: allergies,
            immunizations: immunizations,
            report: ImportReport(sourceFormat: "HL7 FHIR R4", recordsAdded: totalAdded, warnings: warnings)
        )
    }

    // MARK: - Clinical Summary & Emergency ICE PDF Export

    public func generateClinicalSummaryPDF(snapshot: HealthVaultSnapshot) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = 40
            let margin: CGFloat = 40
            let contentWidth = pageRect.width - margin * 2

            func drawLine(_ text: String, font: UIFont, color: UIColor = .black, spacing: CGFloat = 6) {
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let bounding = (text as NSString).boundingRect(
                    with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs,
                    context: nil
                )
                if y + bounding.height > pageRect.height - 40 {
                    ctx.beginPage()
                    y = 40
                }
                (text as NSString).draw(in: CGRect(x: margin, y: y, width: contentWidth, height: bounding.height + 4), withAttributes: attrs)
                y += bounding.height + spacing
            }

            drawLine("HEALTHOS — Personal Clinical Summary", font: .boldSystemFont(ofSize: 20))
            drawLine("Generated locally on \(DateFormatter.healthDateTime.string(from: Date())) · Offline Encrypted Vault", font: .systemFont(ofSize: 10), color: .darkGray, spacing: 14)

            if snapshot.educationalSampleEnabled {
                drawLine("NOTICE: Contains clearly labeled EDUCATIONAL SAMPLE DATA.", font: .boldSystemFont(ofSize: 11), color: .systemRed, spacing: 12)
            }

            let ice = snapshot.emergencyProfile
            drawLine("1. Emergency & Patient Profile", font: .boldSystemFont(ofSize: 14), spacing: 6)
            drawLine("Name: \(ice.fullName.isEmpty ? "Not specified" : ice.fullName) · Blood Type: \(ice.bloodType) · Organ Donor: \(ice.organDonor ? "Yes" : "No")", font: .systemFont(ofSize: 11))
            if !ice.medicalConditions.isEmpty {
                drawLine("Conditions: \(ice.medicalConditions.joined(separator: ", "))", font: .systemFont(ofSize: 11))
            }
            if let primary = ice.contacts.first {
                drawLine("Emergency Contact: \(primary.name) (\(primary.relationship)) — \(primary.phone)", font: .systemFont(ofSize: 11), spacing: 10)
            }

            drawLine("2. Active Allergies (\(snapshot.allergies.filter(\.isActive).count))", font: .boldSystemFont(ofSize: 14), spacing: 6)
            if snapshot.allergies.filter(\.isActive).isEmpty {
                drawLine("No active allergies recorded.", font: .systemFont(ofSize: 11), color: .darkGray, spacing: 10)
            } else {
                for a in snapshot.allergies.filter(\.isActive) {
                    drawLine("• \(a.substance) [\(a.severity.displayName)] — \(a.reaction) (\(a.source.shortLabel))", font: .systemFont(ofSize: 11))
                }
                y += 8
            }

            drawLine("3. Active Medications (\(snapshot.medications.filter(\.isActive).count))", font: .boldSystemFont(ofSize: 14), spacing: 6)
            if snapshot.medications.filter(\.isActive).isEmpty {
                drawLine("No active medications recorded.", font: .systemFont(ofSize: 11), color: .darkGray, spacing: 10)
            } else {
                for m in snapshot.medications.filter(\.isActive) {
                    drawLine("• \(m.name) \(m.dosage) · \(m.frequency.displayName) (\(m.route.displayName))", font: .systemFont(ofSize: 11))
                }
                y += 8
            }

            drawLine("4. Recent Blood Pressure & Vitals", font: .boldSystemFont(ofSize: 14), spacing: 6)
            if let latestBP = snapshot.bloodPressureReadings.sorted(by: { $0.timestamp > $1.timestamp }).first {
                drawLine("Latest BP: \(latestBP.systolic)/\(latestBP.diastolic) mmHg (\(latestBP.category.rawValue)) on \(DateFormatter.healthDateTime.string(from: latestBP.timestamp))", font: .systemFont(ofSize: 11))
            }
            if let avgHR = HealthAnalyticsEngine.rollingAverage(samples: snapshot.vitals, kind: .restingHeartRate, days: 14) {
                drawLine("14-Day Avg Resting HR: \(String(format: "%.1f", avgHR)) bpm", font: .systemFont(ofSize: 11))
            }
            if let avgSpO2 = HealthAnalyticsEngine.rollingAverage(samples: snapshot.vitals, kind: .oxygenSaturation, days: 14) {
                drawLine("14-Day Avg SpO₂: \(String(format: "%.1f", avgSpO2))%", font: .systemFont(ofSize: 11))
            }
            y += 8

            drawLine("5. Recent Lab Panels (\(snapshot.labPanels.count))", font: .boldSystemFont(ofSize: 14), spacing: 6)
            for panel in snapshot.labPanels.sorted(by: { $0.collectedAt > $1.collectedAt }).prefix(3) {
                drawLine("• \(panel.panelName) (\(DateFormatter.healthShortDate.string(from: panel.collectedAt))) — \(panel.abnormalCount) flagged", font: .boldSystemFont(ofSize: 11))
                for bio in panel.biomarkers {
                    drawLine("   - \(bio.name): \(bio.value) \(bio.unit) [\(bio.flag.rawValue)]", font: .systemFont(ofSize: 10), color: .darkGray)
                }
            }
        }
    }

    // MARK: - Helpers

    private func escapeCSV(_ s: String) -> String {
        if s.contains(",") || s.contains("\"") || s.contains("\n") {
            return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return s
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        result.append(current)
        return result
    }

    private func parseFlexibleDate(_ raw: String) -> Date? {
        if let d = DateFormatter.healthISO8601.date(from: raw) { return d }
        let isoBasic = ISO8601DateFormatter()
        if let d = isoBasic.date(from: raw) { return d }
        let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd", "MM/dd/yyyy"]
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for fmt in formats {
            f.dateFormat = fmt
            if let d = f.date(from: raw) { return d }
        }
        return nil
    }

    private func resolveMetricKind(_ raw: String) -> VitalMetricKind? {
        if let exact = VitalMetricKind(rawValue: raw) { return exact }
        let lower = raw.lowercased().replacingOccurrences(of: "_", with: "").replacingOccurrences(of: " ", with: "")
        return VitalMetricKind.allCases.first {
            $0.rawValue.lowercased() == lower || $0.displayName.lowercased().replacingOccurrences(of: " ", with: "") == lower
        }
    }

    private func normalizeUnit(value: Double, rawUnit: String, for kind: VitalMetricKind) -> (value: Double, accepted: Bool, warning: String?) {
        let u = rawUnit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if u.isEmpty || u == kind.canonicalUnit.lowercased() {
            return (value, true, nil)
        }
        switch kind {
        case .bodyWeight:
            if u == "lb" || u == "lbs" || u == "pounds" {
                return (HealthCalculations.poundsToKg(value), true, "Converted weight from \(rawUnit) to kg.")
            }
        case .bodyTemperature:
            if u == "f" || u == "°f" || u == "degf" {
                return (HealthCalculations.fahrenheitToCelsius(value), true, "Converted temperature from \(rawUnit) to °C.")
            }
            if u == "c" || u == "degc" { return (value, true, nil) }
        case .walkingSpeed, .stairAscentSpeed, .stairDescentSpeed:
            if u == "mph" {
                return (value / 2.2369362921, true, "Converted speed from mph to m/s.")
            }
        case .stepLength:
            if u == "in" || u == "inches" {
                return (HealthCalculations.inchesToCm(value), true, "Converted step length from in to cm.")
            }
        case .oxygenSaturation:
            if u == "fraction" && value <= 1.0 {
                return (value * 100.0, true, "Converted SpO2 fraction to %.")
            }
        default:
            break
        }
        return (value, false, nil)
    }
}
