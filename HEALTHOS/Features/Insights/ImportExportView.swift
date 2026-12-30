import SwiftUI
import UniformTypeIdentifiers

public struct ImportExportView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme

    @State private var backupPassphrase = ""
    @State private var restorePassphrase = ""
    @State private var importMode: ImportMode = .jsonBackup
    @State private var showFileImporter = false
    @State private var exportFileURL: URL?
    @State private var exportLabel = ""
    @State private var feedbackMessage: String?
    @State private var isErrorFeedback = false

    private enum ImportMode: String, CaseIterable, Identifiable {
        case jsonBackup = "HEALTHOS JSON Backup"
        case encryptedBackup = "Encrypted Backup (.healthos)"
        case csvVitals = "CSV Vitals / BP"
        case fhirR4 = "HL7 FHIR R4 Bundle"
        var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 16) {
                if let feedbackMessage {
                    HealthCard(accentEdge: isErrorFeedback ? theme.criticalRed : theme.emerald) {
                        Text(feedbackMessage)
                            .font(.caption)
                            .foregroundStyle(isErrorFeedback ? theme.criticalRed : theme.emerald)
                    }
                }

                // Export Section
                HealthCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderView("Secure Local Export", subtitle: "Files are generated entirely on-device", icon: "square.and.arrow.up")

                        SecureField("Passphrase for Encrypted Backup (8+ chars)", text: $backupPassphrase)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            do {
                                let data = try store.importExport.exportEncryptedBackup(snapshot: store.snapshot, passphrase: backupPassphrase)
                                exportFileURL = try writeTempExport(data: data, fileName: "HEALTHOS-Encrypted-Backup.healthos")
                                exportLabel = "Encrypted Backup Ready (\(data.count) bytes)"
                                setFeedback("Generated AES-256-GCM encrypted backup with SHA-256 integrity envelope.", isError: false)
                            } catch {
                                setFeedback(error.localizedDescription, isError: true)
                            }
                        } label: {
                            Label("Generate Encrypted .healthos Backup", systemImage: "lock.doc.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.emerald)
                        .disabled(backupPassphrase.count < 8)

                        HStack(spacing: 10) {
                            Button {
                                do {
                                    let data = try store.importExport.exportPlainJSON(snapshot: store.snapshot)
                                    exportFileURL = try writeTempExport(data: data, fileName: "HEALTHOS-Backup.json")
                                    exportLabel = "JSON Backup Ready"
                                    setFeedback("Generated verified JSON backup (\(data.count) bytes).", isError: false)
                                } catch {
                                    setFeedback(error.localizedDescription, isError: true)
                                }
                            } label: {
                                Label("Export JSON", systemImage: "curlybraces").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.cyan)

                            Button {
                                let data = store.importExport.exportVitalsCSV(snapshot: store.snapshot)
                                if let url = try? writeTempExport(data: data, fileName: "HEALTHOS-Vitals.csv") {
                                    exportFileURL = url
                                    exportLabel = "CSV Export Ready"
                                    setFeedback("Generated CSV vitals export (\(data.count) bytes).", isError: false)
                                }
                            } label: {
                                Label("Export CSV", systemImage: "tablecells").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.violet)
                        }

                        Button {
                            let pdfData = store.importExport.generateClinicalSummaryPDF(snapshot: store.snapshot)
                            if let url = try? writeTempExport(data: pdfData, fileName: "HEALTHOS-Clinical-Summary.pdf") {
                                exportFileURL = url
                                exportLabel = "Clinical PDF Ready"
                                setFeedback("Generated Clinical Summary PDF (\(pdfData.count) bytes).", isError: false)
                            }
                        } label: {
                            Label("Generate Doctor Summary PDF", systemImage: "doc.richtext.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(theme.emerald)

                        if let exportFileURL {
                            ShareLink(item: exportFileURL) {
                                Label("Share: \(exportLabel)", systemImage: "square.and.arrow.up.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.cyan)
                        }
                    }
                }

                // Import & Restore Section
                HealthCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderView("Validated Import & Restore", subtitle: "Duplicate detection & unit normalization enabled", icon: "square.and.arrow.down")
                        Picker("Import Format", selection: $importMode) {
                            ForEach(ImportMode.allCases) { m in Text(m.rawValue).tag(m) }
                        }
                        .pickerStyle(.menu)

                        if importMode == .encryptedBackup {
                            SecureField("Decryption Passphrase", text: $restorePassphrase)
                                .textFieldStyle(.roundedBorder)
                        }

                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Choose File to Import", systemImage: "folder.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.violet)
                    }
                }

                if let report = store.lastImportReport {
                    HealthCard {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionHeaderView("Last Import Report (\(report.sourceFormat))", icon: "checkmark.seal")
                            Text("Added: \(report.recordsAdded) · Duplicates Skipped: \(report.duplicatesSkipped)")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(theme.emerald)
                            if !report.warnings.isEmpty {
                                Text("Warnings (\(report.warnings.count)): " + report.warnings.prefix(3).joined(separator: " | "))
                                    .font(.caption2).foregroundStyle(theme.warningAmber)
                            }
                            if !report.errors.isEmpty {
                                Text("Skipped Invalid Rows (\(report.errors.count)): " + report.errors.prefix(3).joined(separator: " | "))
                                    .font(.caption2).foregroundStyle(theme.criticalRed)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Import & Export")
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.json, .commaSeparatedText, .plainText, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let report: ImportReport
                    switch importMode {
                    case .jsonBackup:
                        report = try store.restoreFromBackupData(data, passphrase: nil)
                    case .encryptedBackup:
                        report = try store.restoreFromBackupData(data, passphrase: restorePassphrase)
                    case .csvVitals:
                        report = try store.importCSVData(data, fileName: url.lastPathComponent)
                    case .fhirR4:
                        report = try store.importFHIRData(data, fileName: url.lastPathComponent)
                    }
                    setFeedback("Import complete: \(report.recordsAdded) added, \(report.duplicatesSkipped) duplicates skipped.", isError: false)
                } catch {
                    setFeedback(error.localizedDescription, isError: true)
                }
            case .failure(let error):
                setFeedback(HealthLogger.shared.sanitizedErrorDescription(error), isError: true)
            }
        }
    }

    private func writeTempExport(data: Data, fileName: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    private func setFeedback(_ message: String, isError: Bool) {
        feedbackMessage = message
        isErrorFeedback = isError
    }
}
