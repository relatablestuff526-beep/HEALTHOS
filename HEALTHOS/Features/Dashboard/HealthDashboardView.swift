import SwiftUI

public struct HealthDashboardView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    let openEmergency: () -> Void

    @State private var showQuickEntrySheet = false
    @State private var showCustomizationSheet = false

    public init(openEmergency: @escaping () -> Void) {
        self.openEmergency = openEmergency
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let cfg = store.snapshot.dashboardConfig

        ScrollView {
            LazyVStack(spacing: cfg.compactMode ? 12 : 16) {
                if store.snapshot.educationalSampleEnabled {
                    EducationalSampleBanner {
                        store.clearEducationalSampleData()
                    }
                }

                if let syncMsg = store.lastSyncMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.emerald)
                        Text(syncMsg).font(.caption).foregroundStyle(theme.secondaryText)
                        Spacer()
                    }
                    .padding(.horizontal, 4)
                }

                if let err = store.lastErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(theme.warningAmber)
                        Text(err).font(.caption).foregroundStyle(theme.warningAmber)
                        Spacer()
                    }
                    .padding(.horizontal, 4)
                }

                // Quick action ribbon
                quickActionBar(theme: theme)

                // Modular customizable cards
                ForEach(cfg.visibleCards) { card in
                    cardView(for: card, theme: theme)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("HEALTHOS")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    openEmergency()
                } label: {
                    Label("ICE", systemImage: "cross.case.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(theme.criticalRed)
                }
                .accessibilityIdentifier("dashboardEmergencyButton")
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showQuickEntrySheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
                .accessibilityLabel("Quick Log Measurement")
                .accessibilityIdentifier("dashboardQuickLogButton")

                Button {
                    showCustomizationSheet = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Customize Dashboard")
                .accessibilityIdentifier("dashboardCustomizeButton")
            }
        }
        .sheet(isPresented: $showQuickEntrySheet) {
            QuickLogMeasurementSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showCustomizationSheet) {
            NavigationStack {
                DashboardCustomizationView()
                    .environmentObject(store)
            }
        }
    }

    private func quickActionBar(theme: HealthOSTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Button {
                    store.addHydration(milliliters: 250)
                } label: {
                    Label("+250 mL Water", systemImage: "drop.fill")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.cyan)
                .accessibilityIdentifier("quickAddWaterButton")

                Button {
                    showQuickEntrySheet = true
                } label: {
                    Label("Log Vital / BP", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(theme.emerald)

                Button {
                    Task { await store.requestHealthKitAuthorizationAndSync() }
                } label: {
                    if store.isSyncingHealthKit {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Sync HealthKit", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(.bordered)
                .tint(theme.violet)
                .disabled(store.isSyncingHealthKit)

                if !store.snapshot.educationalSampleEnabled {
                    Button {
                        store.enableEducationalSampleData()
                    } label: {
                        Label("Load Sample Demo", systemImage: "flask")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    .accessibilityIdentifier("loadSampleDemoButton")
                }
            }
        }
    }

    @ViewBuilder
    private func cardView(for card: DashboardCardID, theme: HealthOSTheme) -> some View {
        switch card {
        case .vitalityOverview:
            vitalityCard(theme: theme)
        case .cardiacSummary:
            NavigationLink { CardiacAnalyticsView() } label: {
                cardiacCard(theme: theme)
            }.buttonStyle(.plain)
        case .bloodPressure:
            NavigationLink { BloodPressureView() } label: {
                bloodPressureCard(theme: theme)
            }.buttonStyle(.plain)
        case .sleepSummary:
            NavigationLink { SleepIntelligenceView() } label: {
                sleepCard(theme: theme)
            }.buttonStyle(.plain)
        case .respiratorySummary:
            NavigationLink { RespiratoryHealthView() } label: {
                respiratoryCard(theme: theme)
            }.buttonStyle(.plain)
        case .medicationsToday:
            NavigationLink { MedicationManagementView() } label: {
                medicationsCard(theme: theme)
            }.buttonStyle(.plain)
        case .hydrationTracker:
            NavigationLink { NutritionHydrationView() } label: {
                hydrationCard(theme: theme)
            }.buttonStyle(.plain)
        case .fitnessActivity:
            NavigationLink { FitnessTrackingView() } label: {
                fitnessCard(theme: theme)
            }.buttonStyle(.plain)
        case .mentalWellness:
            NavigationLink { MentalWellnessView() } label: {
                mentalWellnessCard(theme: theme)
            }.buttonStyle(.plain)
        case .goalsProgress:
            NavigationLink { HealthGoalsView() } label: {
                goalsCard(theme: theme)
            }.buttonStyle(.plain)
        case .upcomingAppointments:
            NavigationLink { AppointmentsProvidersView() } label: {
                appointmentsCard(theme: theme)
            }.buttonStyle(.plain)
        case .emergencyCard:
            Button { openEmergency() } label: {
                emergencyCard(theme: theme)
            }.buttonStyle(.plain)
        }
    }

    private func vitalityCard(theme: HealthOSTheme) -> some View {
        let score = HealthAnalyticsEngine.computeVitalityScore(snapshot: store.snapshot)
        return HealthCard(accentEdge: theme.primaryAccent) {
            HStack(spacing: 16) {
                VitalityRingGauge(score: score, tint: theme.primaryAccent, secondaryTint: theme.cyan)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Vitality Command Center")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(theme.primaryText)
                    if let score {
                        Text("Composite index \(score)/100 computed strictly from recorded sleep, cardiac, respiratory, BP, and adherence data.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                    } else {
                        Text("No personal telemetry recorded yet. Connect Apple Health, log a measurement, or import records to begin.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    HStack(spacing: 8) {
                        Label("\(store.totalRecordCount()) records", systemImage: "cylinder.split.1x2.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.primaryAccent)
                        Label("AES-256 Encrypted", systemImage: "lock.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.cyan)
                    }
                }
            }
        }
    }

    private func cardiacCard(theme: HealthOSTheme) -> some View {
        let latestHR = store.vitals(of: .heartRate).first
        let latestRHR = store.vitals(of: .restingHeartRate).first
        let latestHRV = store.vitals(of: .hrvSDNN).first
        return HealthCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeaderView("Cardiac Telemetry", icon: "heart.fill")
                    if let src = latestHR?.source ?? latestRHR?.source {
                        DataSourceBadge(source: src)
                    }
                }
                HStack(spacing: 12) {
                    miniStat("Heart Rate", latestHR.map { "\(Int($0.value.rounded())) bpm" } ?? "—", theme.emerald)
                    miniStat("Resting HR", latestRHR.map { "\(Int($0.value.rounded())) bpm" } ?? "—", theme.cyan)
                    miniStat("HRV (SDNN)", latestHRV.map { "\(Int($0.value.rounded())) ms" } ?? "—", theme.violet)
                }
            }
        }
    }

    private func bloodPressureCard(theme: HealthOSTheme) -> some View {
        let latest = store.snapshot.bloodPressureReadings.sorted { $0.timestamp > $1.timestamp }.first
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionHeaderView("Blood Pressure", icon: "gauge.with.dots.needle.67percent")
                    if let latest { DataSourceBadge(source: latest.source) }
                }
                if let latest {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(latest.systolic)/\(latest.diastolic)")
                            .font(.title.weight(.bold).monospacedDigit())
                            .foregroundStyle(theme.primaryText)
                        Text("mmHg")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        Spacer()
                        Text(latest.category.rawValue)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .foregroundStyle(theme.color(for: latest.category))
                            .background(theme.color(for: latest.category).opacity(0.15), in: Capsule())
                    }
                } else {
                    Text("No blood pressure readings recorded yet. Tap to add a cuff reading.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }

    private func sleepCard(theme: HealthOSTheme) -> some View {
        let latest = store.snapshot.sleepSessions.sorted { $0.wakeTime > $1.wakeTime }.first
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionHeaderView("Sleep Intelligence", icon: "moon.stars.fill")
                    if let latest { DataSourceBadge(source: latest.source) }
                }
                if let latest {
                    HStack(spacing: 12) {
                        miniStat("Duration", String(format: "%.1f hrs", latest.totalSleepMinutes / 60.0), theme.violet)
                        miniStat("Efficiency", "\(Int(latest.efficiencyPercent.rounded()))%", theme.emerald)
                        miniStat("Deep / REM", "\(Int(latest.minutes(for: .deep)))m / \(Int(latest.minutes(for: .rem)))m", theme.cyan)
                    }
                } else {
                    Text("No sleep sessions recorded yet. Sync Apple Health or log manually.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }

    private func respiratoryCard(theme: HealthOSTheme) -> some View {
        let spo2 = store.vitals(of: .oxygenSaturation).first
        let rr = store.vitals(of: .respiratoryRate).first
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Respiratory Health", icon: "lungs.fill")
                HStack(spacing: 12) {
                    miniStat("SpO₂", spo2.map { String(format: "%.1f%%", $0.value) } ?? "—", theme.cyan)
                    miniStat("Resp. Rate", rr.map { String(format: "%.1f br/m", $0.value) } ?? "—", theme.emerald)
                }
            }
        }
    }

    private func medicationsCard(theme: HealthOSTheme) -> some View {
        let active = store.snapshot.medications.filter(\.isActive)
        let adherence = HealthCalculations.medicationAdherencePercent(
            medications: store.snapshot.medications,
            logs: store.snapshot.medicationDoseLogs
        )
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Medications Today", icon: "pills.fill")
                HStack(spacing: 12) {
                    miniStat("Active", "\(active.count)", theme.emerald)
                    miniStat("7d Adherence", adherence.map { "\(Int($0.rounded()))%" } ?? "—", theme.cyan)
                    miniStat("Low Supply", "\(active.filter(\.needsRefillSoon).count)", theme.warningAmber)
                }
            }
        }
    }

    private func hydrationCard(theme: HealthOSTheme) -> some View {
        let ml = store.todayHydrationML()
        let target = store.snapshot.dashboardConfig.dailyHydrationTargetML
        let progress = min(1.0, ml / max(1, target))
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Hydration & Nutrition", icon: "drop.fill")
                HStack {
                    Text(HealthCalculations.formattedHydration(ml: ml, unitSystem: store.snapshot.dashboardConfig.unitSystem))
                        .font(.headline.monospacedDigit())
                    Text("of \(HealthCalculations.formattedHydration(ml: target, unitSystem: store.snapshot.dashboardConfig.unitSystem))")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                    Spacer()
                    Text("\(Int(store.todayCalories().rounded())) kcal")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(theme.emerald)
                }
                ProgressView(value: progress)
                    .tint(theme.cyan)
            }
        }
    }

    private func fitnessCard(theme: HealthOSTheme) -> some View {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let recent = store.snapshot.workouts.filter { $0.startDate >= weekAgo }
        let mins = recent.reduce(0.0) { $0 + $1.durationMinutes }
        let kcal = recent.reduce(0.0) { $0 + $1.activeCalories }
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Fitness & Movement (7d)", icon: "figure.run")
                HStack(spacing: 12) {
                    miniStat("Workouts", "\(recent.count)", theme.emerald)
                    miniStat("Active Time", "\(Int(mins.rounded())) min", theme.cyan)
                    miniStat("Burned", "\(Int(kcal.rounded())) kcal", theme.violet)
                }
            }
        }
    }

    private func mentalWellnessCard(theme: HealthOSTheme) -> some View {
        let latest = store.snapshot.moodEntries.sorted { $0.timestamp > $1.timestamp }.first
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Mental Wellness", icon: "brain.head.profile")
                if let latest {
                    HStack(spacing: 12) {
                        miniStat("Mood", "\(latest.moodScore)/10", theme.emerald)
                        miniStat("Energy", "\(latest.energyScore)/10", theme.cyan)
                        miniStat("Stress", "\(latest.stressScore)/10", theme.violet)
                    }
                } else {
                    Text("Log a private encrypted mood check-in or mindful reflection.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }

    private func goalsCard(theme: HealthOSTheme) -> some View {
        let evals = HealthAnalyticsEngine.evaluateGoals(snapshot: store.snapshot)
        let achieved = evals.filter(\.isAchieved).count
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Health Goals", icon: "target")
                if evals.isEmpty {
                    Text("Create measurable daily or weekly health goals.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Text("\(achieved) of \(evals.count) active goals currently met")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.emerald)
                    ForEach(evals.prefix(2)) { ev in
                        HStack {
                            Text(ev.goal.title).font(.caption)
                            Spacer()
                            Text(ev.statusText).font(.caption2.monospacedDigit()).foregroundStyle(theme.secondaryText)
                        }
                    }
                }
            }
        }
    }

    private func appointmentsCard(theme: HealthOSTheme) -> some View {
        let upcoming = store.snapshot.appointments.filter { $0.date >= Date() }.sorted { $0.date < $1.date }
        return HealthCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderView("Upcoming Appointments", icon: "calendar.badge.clock")
                if let next = upcoming.first {
                    Text(next.title)
                        .font(.subheadline.weight(.semibold))
                    Text("\(next.providerName) · \(DateFormatter.healthDateTime.string(from: next.date))")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Text("No upcoming appointments scheduled.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
    }

    private func emergencyCard(theme: HealthOSTheme) -> some View {
        let ice = store.snapshot.emergencyProfile
        return HealthCard(accentEdge: theme.criticalRed) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Emergency Medical Profile (ICE)", systemImage: "cross.case.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.criticalRed)
                    Text(ice.isConfigured ? "Blood Type: \(ice.bloodType) · \(ice.contacts.count) ICE contact(s) · Offline Ready" : "Configure offline emergency blood type, allergies, and ICE contacts.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(theme.criticalRed)
            }
        }
    }

    private func miniStat(_ label: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Quick Log Sheet

private struct QuickLogMeasurementSheet: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int = 0
    @State private var selectedVital: VitalMetricKind = .heartRate
    @State private var vitalValueText: String = ""
    @State private var systolicText: String = "118"
    @State private var diastolicText: String = "76"
    @State private var pulseText: String = "64"
    @State private var notes: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Picker("Measurement Type", selection: $mode) {
                    Text("Vital Metric").tag(0)
                    Text("Blood Pressure").tag(1)
                }
                .pickerStyle(.segmented)

                if mode == 0 {
                    Picker("Metric", selection: $selectedVital) {
                        ForEach(VitalMetricKind.allCases) { kind in
                            Text("\(kind.displayName) (\(kind.canonicalUnit))").tag(kind)
                        }
                    }
                    TextField("Value (\(selectedVital.canonicalUnit))", text: $vitalValueText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("quickLogValueField")
                } else {
                    TextField("Systolic (mmHg)", text: $systolicText)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("quickLogSystolicField")
                    TextField("Diastolic (mmHg)", text: $diastolicText)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("quickLogDiastolicField")
                    TextField("Pulse (optional bpm)", text: $pulseText)
                        .keyboardType(.numberPad)
                }

                TextField("Notes (optional)", text: $notes)
            }
            .navigationTitle("Quick Log")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if mode == 0, let val = Double(vitalValueText) {
                            store.addVital(VitalSample(kind: selectedVital, value: val, notes: notes))
                            dismiss()
                        } else if mode == 1, let sys = Int(systolicText), let dia = Int(diastolicText) {
                            store.addBloodPressure(BloodPressureReading(systolic: sys, diastolic: dia, pulse: Int(pulseText), notes: notes))
                            dismiss()
                        }
                    }
                    .accessibilityIdentifier("quickLogSaveButton")
                }
            }
        }
    }
}
