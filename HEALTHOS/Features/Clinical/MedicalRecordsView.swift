import PDFKit
import SwiftUI
import UniformTypeIdentifiers

public struct MedicalRecordsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var selectedCategory: MedicalRecordCategory? = nil
    @State private var showAddSheet = false
    @State private var showFileImporter = false
    @State private var selectedRecordForPDF: MedicalRecord?
    @State private var statusMessage: String?

    @State private var title = ""
    @State private var category: MedicalRecordCategory = .visitSummary
    @State private var provider = ""
    @State private var facility = ""
    @State private var recordDate = Date()
    @State private var summary = ""
    @State private var tagsText = ""

    public init() {}

    private var filteredRecords: [MedicalRecord] {
        store.snapshot.medicalRecords.filter { rec in
            let matchesCat = selectedCategory == nil || rec.category == selectedCategory
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let matchesQuery = q.isEmpty ||
                rec.title.lowercased().contains(q) ||
                rec.providerName.lowercased().contains(q) ||
                rec.summary.lowercased().contains(q) ||
                rec.ocrExtractedText.lowercased().contains(q) ||
                rec.tags.joined(separator: " ").lowercased().contains(q)
            return matchesCat && matchesQuery
        }.sorted { $0.recordDate > $1.recordDate }
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 14) {
                if let statusMessage {
                    HStack {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(theme.emerald)
                        Text(statusMessage).font(.caption)
                        Spacer()
                    }
                    .padding(10)
                    .background(theme.emerald.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                // Category filter ribbon
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip("All", isSelected: selectedCategory == nil, tint: theme.emerald) {
                            selectedCategory = nil
                        }
                        ForEach(MedicalRecordCategory.allCases) { cat in
                            filterChip(cat.displayName, isSelected: selectedCategory == cat, tint: theme.cyan) {
                                selectedCategory = cat
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button { showAddSheet = true } label: {
                        Label("New Record", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.emerald)
                    .accessibilityIdentifier("addMedicalRecordButton")

                    Button { showFileImporter = true } label: {
                        Label("Import PDF / OCR", systemImage: "doc.viewfinder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(theme.cyan)
                }

                if filteredRecords.isEmpty {
                    EmptyDomainStateView(
                        icon: "doc.text.fill",
                        title: "No Medical Records Found",
                        message: "Add visit summaries, imaging reports, or import PDFs/images for on-device encrypted storage and Vision OCR extraction.",
                        actionTitle: "Add Medical Record"
                    ) { showAddSheet = true }
                } else {
                    ForEach(filteredRecords) { record in
                        HealthCard {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(record.title)
                                        .font(.headline)
                                        .foregroundStyle(theme.primaryText)
                                    Spacer()
                                    DataSourceBadge(source: record.source)
                                }
                                Text("\(record.category.displayName) · \(DateFormatter.healthShortDate.string(from: record.recordDate))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(theme.cyan)
                                if !record.providerName.isEmpty || !record.facilityName.isEmpty {
                                    Text([record.providerName, record.facilityName].filter { !$0.isEmpty }.joined(separator: " — "))
                                        .font(.caption)
                                        .foregroundStyle(theme.secondaryText)
                                }
                                if !record.summary.isEmpty {
                                    Text(record.summary)
                                        .font(.subheadline)
                                        .foregroundStyle(theme.primaryText.opacity(0.9))
                                }
                                if !record.ocrExtractedText.isEmpty {
                                    DisclosureGroup("On-Device OCR Text") {
                                        Text(record.ocrExtractedText)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(theme.secondaryText)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .font(.caption.weight(.semibold))
                                }
                                HStack {
                                    if record.attachmentFileName != nil {
                                        Button {
                                            selectedRecordForPDF = record
                                        } label: {
                                            Label("Inspect Encrypted File", systemImage: "lock.doc.fill")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .buttonStyle(.bordered)
                                        .tint(theme.emerald)
                                        .controlSize(.small)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteMedicalRecord(id: record.id)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                            .font(.caption)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Medical Records")
        .searchable(text: $searchText, prompt: "Search records, providers, or OCR text")
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    TextField("Record Title", text: $title)
                        .autocorrectionDisabled(true)
                        .accessibilityIdentifier("recordTitleField")
                    Picker("Category", selection: $category) {
                        ForEach(MedicalRecordCategory.allCases) { c in Text(c.displayName).tag(c) }
                    }
                    DatePicker("Record Date", selection: $recordDate, displayedComponents: .date)
                    TextField("Provider Name", text: $provider)
                    TextField("Facility / Clinic", text: $facility)
                    TextField("Tags (comma separated)", text: $tagsText)
                    Section("Clinical Summary") {
                        TextEditor(text: $summary).frame(minHeight: 90)
                    }
                }
                .navigationTitle("New Medical Record")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let tags = tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                            let rec = MedicalRecord(
                                title: title,
                                category: category,
                                providerName: provider,
                                facilityName: facility,
                                recordDate: recordDate,
                                summary: summary,
                                tags: tags
                            )
                            try? store.addMedicalRecord(rec)
                            title = ""; provider = ""; facility = ""; summary = ""; tagsText = ""
                            showAddSheet = false
                        }
                        .accessibilityIdentifier("saveMedicalRecordButton")
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.pdf, .png, .jpeg],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    let isPDF = url.pathExtension.lowercased() == "pdf"
                    let name = url.lastPathComponent
                    Task {
                        do {
                            let rec = try await store.importDocumentWithOCR(
                                data: data,
                                fileName: name,
                                isPDF: isPDF,
                                title: name,
                                category: isPDF ? .visitSummary : .imaging
                            )
                            statusMessage = "Encrypted '\(rec.title)' and extracted \(rec.ocrExtractedText.count) characters on-device."
                        } catch {
                            statusMessage = error.localizedDescription
                        }
                    }
                }
            case .failure(let error):
                statusMessage = HealthLogger.shared.sanitizedErrorDescription(error)
            }
        }
        .sheet(item: $selectedRecordForPDF) { record in
            EncryptedAttachmentPreviewSheet(record: record, storage: store.storage)
        }
    }

    private func filterChip(_ title: String, isSelected: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? Color.black : tint)
            .background(isSelected ? tint : tint.opacity(0.14), in: Capsule())
    }
}

private struct EncryptedAttachmentPreviewSheet: View {
    let record: MedicalRecord
    let storage: EncryptedVaultStorage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let stored = record.attachmentFileName,
                   let data = try? storage.loadDocument(storedFileName: stored) {
                    if record.attachmentMIMEType == "application/pdf", let pdfDoc = PDFDocument(data: data) {
                        PDFKitRepresentedView(document: pdfDoc)
                    } else if let img = UIImage(data: data) {
                        ScrollView {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                                .padding()
                        }
                    } else {
                        Text("Decrypted \(data.count) bytes. Preview unavailable for this binary type.")
                            .padding()
                    }
                } else {
                    Text("Unable to decrypt attached document.")
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }
            .navigationTitle(record.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct PDFKitRepresentedView: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = document
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = document
    }
}
