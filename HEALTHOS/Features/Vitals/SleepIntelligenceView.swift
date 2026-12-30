import SwiftUI

public struct SleepIntelligenceView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false
    @State private var bedtime = Calendar.current.date(byAdding: .hour, value: -8, to: Date()) ?? Date()
    @State private var wakeTime = Date()
    @State private var deepMinutes: Double = 90
    @State private var remMinutes: Double = 105
    @State private var awakeMinutes: Double = 15
    @State private var notes = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let sessions = store.snapshot.sleepSessions.sorted { $0.wakeTime > $1.wakeTime }
        let targetHrs = store.snapshot.dashboardConfig.dailySleepTargetHours
        let recent7 = Array(sessions.prefix(7))
        let debt = HealthCalculations.sleepDebtHours(sessions: recent7, targetHoursPerNight: targetHrs)
        let consistency = HealthCalculations.sleepConsistencyScore(sessions: recent7)
        let avgDuration = recent7.isEmpty ? nil : recent7.reduce(0.0) { $0 + ($1.totalSleepMinutes / 60.0) } / Double(recent7.count)
        let avgEfficiency = recent7.isEmpty ? nil : recent7.reduce(0.0) { $0 + $1.efficiencyPercent } / Double(recent7.count)

        ScrollView {
            LazyVStack(spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    MetricTileView(
                        title: "7d Avg Sleep",
                        value: avgDuration.map { String(format: "%.1f", $0) } ?? "—",
                        unit: "hrs",
                        icon: "moon.zzz.fill",
                        tint: theme.violet,
                        subtitle: "Target \(String(format: "%.1f", targetHrs))h"
                    )
                    MetricTileView(
                        title: "Efficiency",
                        value: avgEfficiency.map { "\(Int($0.rounded()))" } ?? "—",
                        unit: "%",
                        icon: "sparkles",
                        tint: theme.emerald
                    )
                    MetricTileView(
                        title: "7d Sleep Debt",
                        value: recent7.isEmpty ? "—" : String(format: "%.1f", debt),
                        unit: "hrs",
                        icon: "clock.badge.exclamationmark",
                        tint: debt > 3 ? theme.warningAmber : theme.cyan
                    )
                    MetricTileView(
                        title: "Consistency",
                        value: recent7.isEmpty ? "—" : "\(Int(consistency.rounded()))",
                        unit: "/100",
                        icon: "calendar.badge.checkmark",
                        tint: theme.emerald
                    )
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Sleep Architecture", subtitle: "Deep, REM, Core & Awake distribution", icon: "chart.bar.fill")
                        SleepStagesChart(
                            sessions: sessions,
                            emerald: theme.emerald,
                            cyan: theme.cyan,
                            violet: theme.violet,
                            amber: theme.warningAmber
                        )
                    }
                }

                if sessions.isEmpty {
                    EmptyDomainStateView(
                        icon: "moon.stars",
                        title: "No Sleep Sessions Recorded",
                        message: "Sync Apple Watch sleep tracking via HealthKit or log a sleep session manually.",
                        actionTitle: "Log Sleep Session"
                    ) { showAddSheet = true }
                } else {
                    HealthCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView("Sleep History", icon: "bed.double.fill")
                            ForEach(sessions.prefix(14)) { s in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(DateFormatter.healthShortDate.string(from: s.wakeTime))
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text(String(format: "%.1f hrs · %d%%", s.totalSleepMinutes / 60.0, Int(s.efficiencyPercent.rounded())))
                                            .font(.subheadline.weight(.bold).monospacedDigit())
                                            .foregroundStyle(theme.violet)
                                    }
                                    HStack {
                                        Text("Deep \(Int(s.minutes(for: .deep)))m · REM \(Int(s.minutes(for: .rem)))m · Core \(Int(s.minutes(for: .core)))m")
                                            .font(.caption2).foregroundStyle(.secondary)
                                        Spacer()
                                        DataSourceBadge(source: s.source)
                                        Button(role: .destructive) {
                                            store.deleteSleepSession(id: s.id)
                                        } label: { Image(systemName: "trash").font(.caption) }
                                        .buttonStyle(.borderless)
                                    }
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
        .navigationTitle("Sleep Intelligence")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    DatePicker("Bedtime", selection: $bedtime)
                    DatePicker("Wake Time", selection: $wakeTime)
                    Stepper("Deep Sleep: \(Int(deepMinutes)) min", value: $deepMinutes, in: 0...300, step: 15)
                    Stepper("REM Sleep: \(Int(remMinutes)) min", value: $remMinutes, in: 0...300, step: 15)
                    Stepper("Awake Time: \(Int(awakeMinutes)) min", value: $awakeMinutes, in: 0...180, step: 5)
                    TextField("Notes", text: $notes)
                }
                .navigationTitle("Log Sleep Session")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let totalInBed = max(60, wakeTime.timeIntervalSince(bedtime) / 60.0)
                            let coreMins = max(0, totalInBed - deepMinutes - remMinutes - awakeMinutes)
                            let t1 = bedtime.addingTimeInterval(coreMins * 60)
                            let t2 = t1.addingTimeInterval(deepMinutes * 60)
                            let t3 = t2.addingTimeInterval(remMinutes * 60)
                            let segments = [
                                SleepStageSegment(stage: .core, startDate: bedtime, endDate: t1),
                                SleepStageSegment(stage: .deep, startDate: t1, endDate: t2),
                                SleepStageSegment(stage: .rem, startDate: t2, endDate: t3),
                                SleepStageSegment(stage: .awake, startDate: t3, endDate: wakeTime)
                            ]
                            store.addSleepSession(SleepSession(bedtime: bedtime, wakeTime: wakeTime, segments: segments, notes: notes))
                            showAddSheet = false
                        }
                    }
                }
            }
        }
    }
}
