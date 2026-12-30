import SwiftUI

public struct LabManagementView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddPanel = false
    @State private var showConverter = false

    @State private var panelName = "Metabolic Panel"
    @State private var facility = ""
    @State private var provider = ""
    @State private var collectedAt = Date()
    @State private var bioName = "Fasting Glucose"
    @State private var bioValue = "92"
    @State private var bioUnit = "mg/dL"
    @State private var bioLow = "70"
    @State private var bioHigh = "99"

    // Converter state
    @State private var convKind = 0 // 0 = Glucose, 1 = Cholesterol
    @State private var convMgDL = "100"

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let panels = store.snapshot.labPanels.sorted { $0.collectedAt > $1.collectedAt }
        let totalFlagged = panels.reduce(0) { $0 + $1.abnormalCount }

        ScrollView {
            LazyVStack(spacing: 16) {
                HStack(spacing: 12) {
                    MetricTileView(title: "Lab Panels", value: "\(panels.count)", icon: "testtube.2", tint: theme.cyan)
                    MetricTileView(title: "Flagged Markers", value: "\(totalFlagged)", icon: "exclamationmark.triangle.fill", tint: totalFlagged > 0 ? theme.warningAmber : theme.emerald)
                }

                // Quick clinical unit converter
                HealthCard {
                    DisclosureGroup("Biomarker Unit Converter (mg/dL ↔ mmol/L)", isExpanded: $showConverter) {
                        VStack(alignment: .leading, spacing: 10) {
                            Picker("Analyte", selection: $convKind) {
                                Text("Glucose").tag(0)
                                Text("Cholesterol (LDL/HDL/Total)").tag(1)
                            }
                            .pickerStyle(.segmented)
                            TextField("Value in mg/dL", text: $convMgDL)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                            if let v = Double(convMgDL) {
                                let mmol = convKind == 0
                                    ? HealthCalculations.glucoseMgDLToMmolL(v)
                                    : HealthCalculations.cholesterolMgDLToMmolL(v)
                                Text("= \(String(format: "%.2f", mmol)) mmol/L")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(theme.emerald)
                            }
                        }
                        .padding(.top, 8)
                    }
                    .font(.subheadline.weight(.semibold))
                }

                if panels.isEmpty {
                    EmptyDomainStateView(
                        icon: "testtube.2",
                        title: "No Laboratory Panels Yet",
                        message: "Add clinical lab panels manually or import an HL7 FHIR R4 Bundle in Insights > Import & Export.",
                        actionTitle: "Add Lab Panel"
                    ) { showAddPanel = true }
                } else {
                    ForEach(panels) { panel in
                        HealthCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(panel.panelName)
                                            .font(.headline)
                                        Text("\(DateFormatter.healthShortDate.string(from: panel.collectedAt)) · \(panel.labFacility)")
                                            .font(.caption)
                                            .foregroundStyle(theme.secondaryText)
                                    }
                                    Spacer()
                                    DataSourceBadge(source: panel.source)
                                }

                                ForEach(panel.biomarkers) { bio in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(bio.name).font(.subheadline.weight(.medium))
                                            Text("Ref: \(bio.referenceRangeDescription)")
                                                .font(.caption2)
                                                .foregroundStyle(theme.secondaryText)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text("\(String(format: "%.1f", bio.value)) \(bio.unit)")
                                                .font(.subheadline.weight(.bold).monospacedDigit())
                                            Text(bio.flag.rawValue)
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(theme.color(for: bio.flag))
                                        }
                                    }
                                    .padding(.vertical, 3)
                                    Divider().opacity(0.2)
                                }

                                HStack {
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteLabPanel(id: panel.id)
                                    } label: {
                                        Label("Delete Panel", systemImage: "trash").font(.caption)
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
        .navigationTitle("Laboratory Management")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddPanel = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddPanel) {
            NavigationStack {
                Form {
                    Section("Panel Metadata") {
                        TextField("Panel Name", text: $panelName)
                        TextField("Laboratory Facility", text: $facility)
                        TextField("Ordering Provider", text: $provider)
                        DatePicker("Collected Date", selection: $collectedAt, displayedComponents: .date)
                    }
                    Section("Primary Biomarker") {
                        TextField("Biomarker Name", text: $bioName)
                        TextField("Numeric Value", text: $bioValue).keyboardType(.decimalPad)
                        TextField("Unit (e.g., mg/dL, %, mIU/L)", text: $bioUnit)
                        TextField("Reference Low (optional)", text: $bioLow).keyboardType(.decimalPad)
                        TextField("Reference High (optional)", text: $bioHigh).keyboardType(.decimalPad)
                    }
                }
                .navigationTitle("Add Lab Panel")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddPanel = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !panelName.isEmpty, let v = Double(bioValue) else { return }
                            let bio = LabBiomarker(
                                name: bioName,
                                value: v,
                                unit: bioUnit,
                                referenceLow: Double(bioLow),
                                referenceHigh: Double(bioHigh)
                            )
                            let panel = LabPanel(
                                panelName: panelName,
                                labFacility: facility,
                                orderingProvider: provider,
                                collectedAt: collectedAt,
                                reportedAt: collectedAt,
                                biomarkers: [bio]
                            )
                            store.addLabPanel(panel)
                            showAddPanel = false
                        }
                    }
                }
            }
        }
    }
}
