import SwiftUI

public struct RespiratoryHealthView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedKind: VitalMetricKind = .oxygenSaturation
    @State private var showAddSheet = false
    @State private var inputValue = ""
    @State private var inputNotes = ""

    private let respKinds: [VitalMetricKind] = [.oxygenSaturation, .respiratoryRate, .peakExpiratoryFlow, .fev1]

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let spo2 = store.vitals(of: .oxygenSaturation)
        let rr = store.vitals(of: .respiratoryRate)
        let pef = store.vitals(of: .peakExpiratoryFlow)
        let fev1 = store.vitals(of: .fev1)
        let activeSamples = store.vitals(of: selectedKind)

        ScrollView {
            LazyVStack(spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    MetricTileView(
                        title: "Blood Oxygen (SpO₂)",
                        value: spo2.first.map { String(format: "%.1f", $0.value) } ?? "—",
                        unit: "%",
                        icon: "lungs.fill",
                        tint: theme.cyan,
                        subtitle: spo2.first.map { HealthCalculations.classifySpO2($0.value).rawValue }
                    )
                    MetricTileView(
                        title: "Respiratory Rate",
                        value: rr.first.map { String(format: "%.1f", $0.value) } ?? "—",
                        unit: "br/min",
                        icon: "wind",
                        tint: theme.emerald,
                        subtitle: rr.first.map { HealthCalculations.classifyRespiratoryRate($0.value) }
                    )
                    MetricTileView(
                        title: "Peak Flow (PEF)",
                        value: pef.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                        unit: "L/min",
                        icon: "gauge.open.with.lines.needle.33percent",
                        tint: theme.violet
                    )
                    MetricTileView(
                        title: "FEV₁",
                        value: fev1.first.map { String(format: "%.2f", $0.value) } ?? "—",
                        unit: "L",
                        icon: "waveform.path.ecg.rectangle",
                        tint: theme.emerald
                    )
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderView("Respiratory Trends", icon: "chart.line.uptrend.xyaxis")
                        Picker("Metric", selection: $selectedKind) {
                            Text("SpO₂").tag(VitalMetricKind.oxygenSaturation)
                            Text("Resp Rate").tag(VitalMetricKind.respiratoryRate)
                            Text("PEF").tag(VitalMetricKind.peakExpiratoryFlow)
                            Text("FEV₁").tag(VitalMetricKind.fev1)
                        }
                        .pickerStyle(.segmented)
                        VitalTrendChart(samples: activeSamples, tint: theme.cyan, unit: selectedKind.canonicalUnit)
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Recorded Readings", icon: "list.bullet.clipboard")
                        if activeSamples.isEmpty {
                            Text("No \(selectedKind.displayName) measurements recorded yet.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(activeSamples.prefix(12)) { sample in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(String(format: "%.1f", sample.value)) \(sample.unit)")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                        Text(DateFormatter.healthDateTime.string(from: sample.timestamp))
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    DataSourceBadge(source: sample.source)
                                    Button(role: .destructive) {
                                        store.deleteVital(id: sample.id)
                                    } label: { Image(systemName: "trash").font(.caption) }
                                    .buttonStyle(.borderless)
                                }
                                Divider().opacity(0.2)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Respiratory Health")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("Metric", selection: $selectedKind) {
                        ForEach(respKinds) { k in Text(k.displayName).tag(k) }
                    }
                    TextField("Value (\(selectedKind.canonicalUnit))", text: $inputValue).keyboardType(.decimalPad)
                    TextField("Notes", text: $inputNotes)
                }
                .navigationTitle("Log Respiratory Metric")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if let v = Double(inputValue) {
                                store.addVital(VitalSample(kind: selectedKind, value: v, notes: inputNotes))
                                inputValue = ""
                                inputNotes = ""
                                showAddSheet = false
                            }
                        }
                    }
                }
            }
        }
    }
}
