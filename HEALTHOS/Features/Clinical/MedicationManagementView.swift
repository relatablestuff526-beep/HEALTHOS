import SwiftUI

public struct MedicationManagementView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false
    @State private var statusBanner: String?

    @State private var name = ""
    @State private var dosage = ""
    @State private var route: MedicationRoute = .oral
    @State private var frequency: MedicationFrequency = .onceDaily
    @State private var scheduleHour = 8
    @State private var prescriber = ""
    @State private var pillsRemaining = 30
    @State private var refillsRemaining = 2
    @State private var isCritical = false
    @State private var reminderEnabled = true
    @State private var instructions = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let activeMeds = store.snapshot.medications.filter(\.isActive)
        let adherence = HealthCalculations.medicationAdherencePercent(
            medications: store.snapshot.medications,
            logs: store.snapshot.medicationDoseLogs
        )

        ScrollView {
            LazyVStack(spacing: 16) {
                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(theme.emerald)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.emerald.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                HStack(spacing: 12) {
                    MetricTileView(title: "Active Meds", value: "\(activeMeds.count)", icon: "pills.fill", tint: theme.violet)
                    MetricTileView(
                        title: "7d Adherence",
                        value: adherence.map { "\(Int($0.rounded()))" } ?? "—",
                        unit: "%",
                        icon: "checkmark.circle.fill",
                        tint: theme.emerald
                    )
                }

                if store.snapshot.medications.isEmpty {
                    EmptyDomainStateView(
                        icon: "pills.fill",
                        title: "No Medications Scheduled",
                        message: "Add prescriptions or supplements to track adherence, refills, privacy-masked notifications, and Apple Reminders.",
                        actionTitle: "Add Medication"
                    ) { showAddSheet = true }
                } else {
                    ForEach(store.snapshot.medications) { med in
                        HealthCard(accentEdge: med.needsRefillSoon ? theme.warningAmber : nil) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(med.name).font(.headline)
                                        Text("\(med.dosage) · \(med.frequency.displayName) · \(med.route.displayName)")
                                            .font(.caption).foregroundStyle(theme.cyan)
                                    }
                                    Spacer()
                                    DataSourceBadge(source: med.source)
                                }

                                HStack(spacing: 12) {
                                    Label("Supply: \(med.pillsRemaining)", systemImage: "shippingbox.fill")
                                        .font(.caption2)
                                        .foregroundStyle(med.needsRefillSoon ? theme.warningAmber : theme.secondaryText)
                                    Label("Refills: \(med.refillsRemaining)", systemImage: "arrow.clockwise")
                                        .font(.caption2)
                                        .foregroundStyle(theme.secondaryText)
                                    if med.isCriticalForEmergency {
                                        Text("ICE CRITICAL")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(theme.criticalRed)
                                    }
                                }

                                if !med.instructions.isEmpty {
                                    Text(med.instructions).font(.caption).foregroundStyle(theme.secondaryText)
                                }

                                HStack(spacing: 8) {
                                    Button {
                                        store.logMedicationDose(medication: med, status: .taken)
                                        statusBanner = "Logged dose taken for \(med.name)."
                                    } label: {
                                        Label("Take Dose", systemImage: "checkmark")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(theme.emerald)
                                    .controlSize(.small)

                                    Button {
                                        store.logMedicationDose(medication: med, status: .skipped)
                                        statusBanner = "Marked dose skipped for \(med.name)."
                                    } label: {
                                        Text("Skip").font(.caption)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)

                                    Button {
                                        Task {
                                            do {
                                                _ = try await store.eventKit.exportMedicationToReminders(med)
                                                statusBanner = "Exported privacy-safe check-in to Apple Reminders."
                                            } catch {
                                                statusBanner = error.localizedDescription
                                            }
                                        }
                                    } label: {
                                        Image(systemName: "checklist")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .accessibilityLabel("Sync to Apple Reminders")

                                    Spacer()

                                    Button(role: .destructive) {
                                        store.deleteMedication(id: med.id)
                                    } label: {
                                        Image(systemName: "trash").font(.caption)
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
        .navigationTitle("Medications")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
                    .accessibilityIdentifier("addMedicationButton")
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    TextField("Medication Name", text: $name).accessibilityIdentifier("medicationNameField")
                    TextField("Dosage (e.g., 10 mg)", text: $dosage).accessibilityIdentifier("medicationDosageField")
                    Picker("Route", selection: $route) {
                        ForEach(MedicationRoute.allCases) { r in Text(r.displayName).tag(r) }
                    }
                    Picker("Frequency", selection: $frequency) {
                        ForEach(MedicationFrequency.allCases) { f in Text(f.displayName).tag(f) }
                    }
                    Stepper("Primary Reminder Hour: \(String(format: "%02d:00", scheduleHour))", value: $scheduleHour, in: 0...23)
                    Stepper("Supply Count: \(pillsRemaining)", value: $pillsRemaining, in: 0...365)
                    Stepper("Refills Remaining: \(refillsRemaining)", value: $refillsRemaining, in: 0...12)
                    TextField("Prescriber", text: $prescriber)
                    TextField("Instructions", text: $instructions)
                    Toggle("List on Emergency Medical Profile (ICE)", isOn: $isCritical)
                    Toggle("Enable Local Reminder Notification", isOn: $reminderEnabled)
                }
                .navigationTitle("Add Medication")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let med = MedicationItem(
                                name: name,
                                dosage: dosage.isEmpty ? "As directed" : dosage,
                                route: route,
                                frequency: frequency,
                                scheduleTimes: [ScheduledClockTime(hour: scheduleHour, minute: 0)],
                                prescriber: prescriber,
                                refillsRemaining: refillsRemaining,
                                pillsRemaining: pillsRemaining,
                                isCriticalForEmergency: isCritical,
                                instructions: instructions,
                                reminderEnabled: reminderEnabled
                            )
                            store.addMedication(med)
                            name = ""; dosage = ""; prescriber = ""; instructions = ""
                            showAddSheet = false
                        }
                        .accessibilityIdentifier("saveMedicationButton")
                    }
                }
            }
        }
    }
}
