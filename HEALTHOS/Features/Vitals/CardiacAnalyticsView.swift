import SwiftUI

public struct CardiacAnalyticsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedKind: VitalMetricKind = .heartRate
    @State private var showAddSheet = false
    @State private var inputValue = ""
    @State private var inputNotes = ""

    private let cardiacKinds: [VitalMetricKind] = [.heartRate, .restingHeartRate, .hrvSDNN, .vo2Max]

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let hrSamples = store.vitals(of: .heartRate)
        let rhrSamples = store.vitals(of: .restingHeartRate)
        let hrvSamples = store.vitals(of: .hrvSDNN)
        let vo2Samples = store.vitals(of: .vo2Max)
        let selectedSamples = store.vitals(of: selectedKind)
        let zones = HealthCalculations.heartRateZones(
            ageYears: store.snapshot.dashboardConfig.userAgeYears,
            restingHR: rhrSamples.first?.value ?? 60
        )

        ScrollView {
            LazyVStack(spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    MetricTileView(
                        title: "Heart Rate",
                        value: hrSamples.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                        unit: "bpm",
                        icon: "heart.fill",
                        tint: theme.emerald,
                        subtitle: hrSamples.first.map { HealthCalculations.heartRateRhythmAssessment(bpm: $0.value, isResting: false) }
                    )
                    MetricTileView(
                        title: "Resting HR",
                        value: rhrSamples.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                        unit: "bpm",
                        icon: "waveform.path.ecg",
                        tint: theme.cyan,
                        subtitle: rhrSamples.first.map { HealthCalculations.heartRateRhythmAssessment(bpm: $0.value, isResting: true) }
                    )
                    MetricTileView(
                        title: "HRV (SDNN)",
                        value: hrvSamples.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                        unit: "ms",
                        icon: "waveform.path",
                        tint: theme.violet,
                        subtitle: HealthAnalyticsEngine.rollingAverage(samples: store.snapshot.vitals, kind: .hrvSDNN, days: 7).map { "7d avg \(Int($0.rounded())) ms" }
                    )
                    MetricTileView(
                        title: "VO₂ Max",
                        value: vo2Samples.first.map { String(format: "%.1f", $0.value) } ?? "—",
                        unit: "mL/kg·m",
                        icon: "flame.fill",
                        tint: theme.warningAmber,
                        subtitle: "Cardio Fitness"
                    )
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderView("Cardiac Trajectory", icon: "chart.xyaxis.line")
                        Picker("Metric", selection: $selectedKind) {
                            ForEach(cardiacKinds) { k in
                                Text(k.displayName.replacingOccurrences(of: "Cardio Fitness ", with: "")).tag(k)
                            }
                        }
                        .pickerStyle(.segmented)
                        VitalTrendChart(samples: selectedSamples, tint: theme.emerald, unit: selectedKind.canonicalUnit)
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView(
                            "Karvonen Heart Rate Zones",
                            subtitle: "Age \(store.snapshot.dashboardConfig.userAgeYears) · Est. Max HR \(HealthCalculations.estimatedMaxHeartRate(ageYears: store.snapshot.dashboardConfig.userAgeYears)) bpm",
                            icon: "bolt.heart.fill"
                        )
                        ForEach(zones) { zone in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(zone.name).font(.subheadline.weight(.semibold))
                                    Text(zone.intensityDescription).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(zone.lowerBPM)–\(zone.upperBPM) bpm")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(theme.cyan)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Recent \(selectedKind.displayName) Entries", icon: "list.bullet")
                        if selectedSamples.isEmpty {
                            Text("No entries recorded yet. Tap + to add a reading or sync Apple Health.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(selectedSamples.prefix(10)) { sample in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("\(String(format: "%.1f", sample.value)) \(sample.unit)")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                        Text(DateFormatter.healthDateTime.string(from: sample.timestamp))
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    DataSourceBadge(source: sample.source)
                                    Button(role: .destructive) {
                                        store.deleteVital(id: sample.id)
                                    } label: {
                                        Image(systemName: "trash").font(.caption)
                                    }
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
        .navigationTitle("Cardiac Analytics")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
                    .accessibilityIdentifier("addCardiacReadingButton")
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("Cardiac Metric", selection: $selectedKind) {
                        ForEach(cardiacKinds) { k in Text(k.displayName).tag(k) }
                    }
                    TextField("Value (\(selectedKind.canonicalUnit))", text: $inputValue).keyboardType(.decimalPad)
                    TextField("Notes (optional)", text: $inputNotes)
                }
                .navigationTitle("Log Cardiac Metric")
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
