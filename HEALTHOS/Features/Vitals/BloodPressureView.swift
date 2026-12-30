import SwiftUI

public struct BloodPressureView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false
    @State private var systolicText = "118"
    @State private var diastolicText = "76"
    @State private var pulseText = "64"
    @State private var arm: MeasurementArm = .left
    @State private var posture: MeasurementPosture = .seated
    @State private var notes = ""
    @State private var syncHealthKit = false

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let readings = store.snapshot.bloodPressureReadings.sorted { $0.timestamp > $1.timestamp }
        let latest = readings.first

        ScrollView {
            LazyVStack(spacing: 16) {
                if let latest {
                    HealthCard(accentEdge: theme.color(for: latest.category)) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Latest Measurement")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.secondaryText)
                                Spacer()
                                DataSourceBadge(source: latest.source)
                            }
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(latest.systolic)/\(latest.diastolic)")
                                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                                Text("mmHg").font(.subheadline).foregroundStyle(.secondary)
                                Spacer()
                                Text(latest.category.rawValue)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .foregroundStyle(theme.color(for: latest.category))
                                    .background(theme.color(for: latest.category).opacity(0.15), in: Capsule())
                            }
                            HStack(spacing: 16) {
                                Label("MAP: \(Int(latest.meanArterialPressure.rounded())) mmHg", systemImage: "waveform.path")
                                Label("Pulse Pressure: \(latest.pulsePressure)", systemImage: "arrow.up.and.down")
                                if let p = latest.pulse {
                                    Label("\(p) bpm", systemImage: "heart.fill")
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(theme.secondaryText)
                        }
                    }
                } else {
                    EmptyDomainStateView(
                        icon: "gauge.with.dots.needle.67percent",
                        title: "No Blood Pressure Readings",
                        message: "Record systolic and diastolic readings to calculate AHA/ACC categories, Mean Arterial Pressure, and trends.",
                        actionTitle: "Log Blood Pressure"
                    ) { showAddSheet = true }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Systolic & Diastolic Trajectory", subtitle: "Dashed lines mark 120/80 mmHg reference", icon: "chart.xyaxis.line")
                        BloodPressureTrendChart(readings: readings, emerald: theme.emerald, cyan: theme.cyan)
                    }
                }

                if !readings.isEmpty {
                    HealthCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView("Reading Log (\(readings.count))", icon: "list.bullet")
                            ForEach(readings) { r in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text("\(r.systolic)/\(r.diastolic) mmHg")
                                                .font(.subheadline.weight(.bold).monospacedDigit())
                                            Text(r.category.rawValue)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(theme.color(for: r.category))
                                        }
                                        Text("\(DateFormatter.healthDateTime.string(from: r.timestamp)) · \(r.arm.displayName), \(r.posture.displayName)")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteBloodPressure(id: r.id)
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
        .navigationTitle("Blood Pressure")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
                    .accessibilityIdentifier("addBloodPressureButton")
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Section("Cuff Measurement") {
                        TextField("Systolic (mmHg)", text: $systolicText)
                            .keyboardType(.numberPad)
                            .accessibilityIdentifier("bpSystolicField")
                        TextField("Diastolic (mmHg)", text: $diastolicText)
                            .keyboardType(.numberPad)
                            .accessibilityIdentifier("bpDiastolicField")
                        TextField("Pulse (bpm, optional)", text: $pulseText)
                            .keyboardType(.numberPad)
                    }
                    Section("Context") {
                        Picker("Arm", selection: $arm) {
                            ForEach(MeasurementArm.allCases) { a in Text(a.displayName).tag(a) }
                        }
                        Picker("Posture", selection: $posture) {
                            ForEach(MeasurementPosture.allCases) { p in Text(p.displayName).tag(p) }
                        }
                        TextField("Notes", text: $notes)
                        Toggle("Also write to Apple Health", isOn: $syncHealthKit)
                    }
                }
                .navigationTitle("Log Blood Pressure")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if let sys = Int(systolicText), let dia = Int(diastolicText),
                               (50...280).contains(sys), (30...180).contains(dia) {
                                let reading = BloodPressureReading(
                                    systolic: sys,
                                    diastolic: dia,
                                    pulse: Int(pulseText),
                                    arm: arm,
                                    posture: posture,
                                    notes: notes
                                )
                                store.addBloodPressure(reading, syncToHealthKit: syncHealthKit)
                                notes = ""
                                showAddSheet = false
                            }
                        }
                        .accessibilityIdentifier("saveBloodPressureButton")
                    }
                }
            }
        }
    }
}
