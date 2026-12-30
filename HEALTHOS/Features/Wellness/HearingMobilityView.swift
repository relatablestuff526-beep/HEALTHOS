import SwiftUI

public struct HearingMobilityView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var segment = 0
    @State private var showAddSheet = false
    @State private var addKind: VitalMetricKind = .environmentalAudio
    @State private var addValue = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let envAudio = store.vitals(of: .environmentalAudio)
        let hpAudio = store.vitals(of: .headphoneAudio)
        let walkSpeed = store.vitals(of: .walkingSpeed)
        let stepLen = store.vitals(of: .stepLength)
        let asym = store.vitals(of: .walkingAsymmetry)
        let dblSup = store.vitals(of: .doubleSupportTime)
        let stability = HealthCalculations.gaitStabilityScore(
            walkingSpeedMPS: walkSpeed.first?.value,
            asymmetryPercent: asym.first?.value,
            doubleSupportPercent: dblSup.first?.value
        )

        ScrollView {
            LazyVStack(spacing: 16) {
                Picker("Domain", selection: $segment) {
                    Text("Hearing Health").tag(0)
                    Text("Mobility Analytics").tag(1)
                }
                .pickerStyle(.segmented)

                if segment == 0 {
                    let peakDB = max(envAudio.first?.value ?? 0, hpAudio.first?.value ?? 0)
                    let safeHours = peakDB > 0 ? HealthCalculations.safeNoiseExposureHours(decibelsA: peakDB) : nil
                    let dose1Hr = peakDB > 0 ? HealthCalculations.dailyNoiseDosePercent(decibelsA: peakDB, durationHours: 1.0) : nil

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricTileView(
                            title: "Ambient Sound",
                            value: envAudio.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                            unit: "dBA",
                            icon: "ear.and.waveform",
                            tint: theme.cyan,
                            subtitle: envAudio.first.map { HealthCalculations.hearingExposureCategory(decibelsA: $0.value) }
                        )
                        MetricTileView(
                            title: "Headphone Audio",
                            value: hpAudio.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                            unit: "dBA",
                            icon: "headphones",
                            tint: theme.violet,
                            subtitle: hpAudio.first.map { HealthCalculations.hearingExposureCategory(decibelsA: $0.value) }
                        )
                        MetricTileView(
                            title: "NIOSH Safe Limit",
                            value: safeHours.map { String(format: "%.1f", $0) } ?? "—",
                            unit: "hrs",
                            icon: "shield.checkered",
                            tint: theme.emerald,
                            subtitle: "85 dBA / 3 dB rule"
                        )
                        MetricTileView(
                            title: "1h Exposure Dose",
                            value: dose1Hr.map { String(format: "%.0f", $0) } ?? "—",
                            unit: "%",
                            icon: "gauge.with.dots.needle.33percent",
                            tint: theme.warningAmber
                        )
                    }

                    HealthCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView("Environmental Sound Trend", icon: "waveform")
                            VitalTrendChart(samples: envAudio, tint: theme.cyan, unit: "dBA")
                        }
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricTileView(
                            title: "Gait Stability",
                            value: stability.map { "\(Int($0.rounded()))" } ?? "—",
                            unit: "/100",
                            icon: "figure.walk.motion",
                            tint: theme.emerald,
                            subtitle: stability.map { $0 >= 80 ? "Strong Stability" : "Monitor Balance" }
                        )
                        MetricTileView(
                            title: "Walking Speed",
                            value: walkSpeed.first.map { String(format: "%.2f", $0.value) } ?? "—",
                            unit: "m/s",
                            icon: "speedometer",
                            tint: theme.cyan
                        )
                        MetricTileView(
                            title: "Step Length",
                            value: stepLen.first.map { "\(Int($0.value.rounded()))" } ?? "—",
                            unit: "cm",
                            icon: "ruler",
                            tint: theme.violet
                        )
                        MetricTileView(
                            title: "Asymmetry / Support",
                            value: asym.first.map { String(format: "%.1f%%", $0.value) } ?? "—",
                            unit: "",
                            icon: "scalemass",
                            tint: theme.warningAmber,
                            subtitle: dblSup.first.map { String(format: "Double support %.1f%%", $0.value) }
                        )
                    }

                    HealthCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView("Walking Speed Trajectory", icon: "chart.xyaxis.line")
                            VitalTrendChart(samples: walkSpeed, tint: theme.emerald, unit: "m/s")
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Hearing & Mobility")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    addKind = segment == 0 ? .environmentalAudio : .walkingSpeed
                    showAddSheet = true
                } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("Metric", selection: $addKind) {
                        ForEach([VitalMetricKind.environmentalAudio, .headphoneAudio, .walkingSpeed, .stepLength, .walkingAsymmetry, .doubleSupportTime, .stairAscentSpeed, .stairDescentSpeed]) { k in
                            Text("\(k.displayName) (\(k.canonicalUnit))").tag(k)
                        }
                    }
                    TextField("Value (\(addKind.canonicalUnit))", text: $addValue).keyboardType(.decimalPad)
                }
                .navigationTitle("Log Measurement")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if let v = Double(addValue) {
                                store.addVital(VitalSample(kind: addKind, value: v))
                                addValue = ""
                                showAddSheet = false
                            }
                        }
                    }
                }
            }
        }
    }
}
