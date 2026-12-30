import SwiftUI

public struct FitnessTrackingView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false

    @State private var kind: WorkoutKind = .running
    @State private var durationMinutes = "35"
    @State private var distanceKM = "5.0"
    @State private var calories = "360"
    @State private var avgHR = "142"
    @State private var notes = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let workouts = store.snapshot.workouts.sorted { $0.startDate > $1.startDate }
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let recent = workouts.filter { $0.startDate >= weekAgo }
        let weeklyMins = recent.reduce(0.0) { $0 + $1.durationMinutes }
        let weeklyKcal = recent.reduce(0.0) { $0 + $1.activeCalories }

        ScrollView {
            LazyVStack(spacing: 16) {
                HStack(spacing: 12) {
                    MetricTileView(title: "7d Workouts", value: "\(recent.count)", icon: "figure.run", tint: theme.emerald)
                    MetricTileView(title: "7d Active Min", value: "\(Int(weeklyMins.rounded()))", unit: "min", icon: "timer", tint: theme.cyan)
                    MetricTileView(title: "7d Energy", value: "\(Int(weeklyKcal.rounded()))", unit: "kcal", icon: "flame.fill", tint: theme.violet)
                }

                if workouts.isEmpty {
                    EmptyDomainStateView(
                        icon: "figure.run",
                        title: "No Workouts Logged",
                        message: "Sync Apple Watch workouts via HealthKit or log training sessions manually.",
                        actionTitle: "Log Workout"
                    ) { showAddSheet = true }
                } else {
                    ForEach(workouts) { w in
                        HealthCard {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: w.kind.sfSymbol)
                                    .font(.title2)
                                    .foregroundStyle(theme.emerald)
                                    .frame(width: 34)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(w.kind.displayName).font(.headline)
                                        Spacer()
                                        Text(HealthCalculations.formattedDuration(seconds: w.durationSeconds))
                                            .font(.subheadline.weight(.bold).monospacedDigit())
                                            .foregroundStyle(theme.cyan)
                                    }
                                    HStack(spacing: 10) {
                                        Text("\(Int(w.activeCalories.rounded())) kcal")
                                        if let dist = w.distanceMeters, dist > 0 {
                                            Text(HealthCalculations.formattedDistance(meters: dist, unitSystem: store.snapshot.dashboardConfig.unitSystem))
                                        }
                                        if let hr = w.averageHeartRate {
                                            Text("Avg \(Int(hr.rounded())) bpm")
                                        }
                                    }
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(theme.secondaryText)

                                    HStack {
                                        Text(DateFormatter.healthDateTime.string(from: w.startDate))
                                            .font(.caption2).foregroundStyle(.secondary)
                                        Spacer()
                                        DataSourceBadge(source: w.source)
                                        Button(role: .destructive) {
                                            store.deleteWorkout(id: w.id)
                                        } label: { Image(systemName: "trash").font(.caption) }
                                        .buttonStyle(.borderless)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Fitness Tracking")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("Activity Type", selection: $kind) {
                        ForEach(WorkoutKind.allCases) { k in Text(k.displayName).tag(k) }
                    }
                    TextField("Duration (minutes)", text: $durationMinutes).keyboardType(.decimalPad)
                    TextField("Distance (km, optional)", text: $distanceKM).keyboardType(.decimalPad)
                    TextField("Active Calories (kcal)", text: $calories).keyboardType(.decimalPad)
                    TextField("Average HR (bpm, optional)", text: $avgHR).keyboardType(.decimalPad)
                    TextField("Notes", text: $notes)
                }
                .navigationTitle("Log Workout")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let mins = Double(durationMinutes) ?? 30
                            let distM = Double(distanceKM).map { $0 * 1000.0 }
                            let kcal = Double(calories) ?? 0
                            store.addWorkout(WorkoutRecord(
                                kind: kind,
                                durationSeconds: mins * 60,
                                distanceMeters: distM,
                                activeCalories: kcal,
                                averageHeartRate: Double(avgHR),
                                notes: notes
                            ))
                            notes = ""
                            showAddSheet = false
                        }
                    }
                }
            }
        }
    }
}
