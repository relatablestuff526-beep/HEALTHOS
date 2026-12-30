import SwiftUI

public struct VitalsHubView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 12) {
                if store.snapshot.educationalSampleEnabled {
                    EducationalSampleBanner { store.clearEducationalSampleData() }
                }

                NavigationLink { CardiacAnalyticsView() } label: {
                    HubFeatureRow(
                        icon: "heart.fill",
                        title: "Cardiac Analytics",
                        subtitle: "Heart rate, resting HR, HRV (SDNN), VO₂ Max, and Karvonen training zones",
                        badge: store.vitals(of: .heartRate).first.map { "\(Int($0.value.rounded())) bpm" },
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("vitals_cardiac_link")

                NavigationLink { RespiratoryHealthView() } label: {
                    HubFeatureRow(
                        icon: "lungs.fill",
                        title: "Respiratory Health",
                        subtitle: "Blood oxygen (SpO₂), respiratory rate, peak expiratory flow, and FEV₁",
                        badge: store.vitals(of: .oxygenSaturation).first.map { "\(Int($0.value.rounded()))%" },
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("vitals_respiratory_link")

                NavigationLink { SleepIntelligenceView() } label: {
                    HubFeatureRow(
                        icon: "moon.stars.fill",
                        title: "Sleep Intelligence",
                        subtitle: "Sleep stages (Deep, REM, Core), efficiency, sleep debt, and bedtime consistency",
                        badge: store.snapshot.sleepSessions.first.map { String(format: "%.1fh", $0.totalSleepMinutes / 60.0) },
                        tint: theme.violet
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("vitals_sleep_link")

                NavigationLink { BloodPressureView() } label: {
                    HubFeatureRow(
                        icon: "gauge.with.dots.needle.67percent",
                        title: "Blood Pressure",
                        subtitle: "Systolic/diastolic logging, AHA/ACC stages, MAP, pulse pressure, dual chart",
                        badge: store.snapshot.bloodPressureReadings.first.map { "\($0.systolic)/\($0.diastolic)" },
                        tint: theme.warningAmber
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("vitals_bp_link")

                NavigationLink { HearingMobilityView() } label: {
                    HubFeatureRow(
                        icon: "ear.and.waveform",
                        title: "Hearing & Mobility Analytics",
                        subtitle: "WHO/NIOSH sound exposure dose, headphone audio, walking speed & gait stability",
                        badge: store.vitals(of: .walkingSpeed).first.map { String(format: "%.2f m/s", $0.value) },
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("vitals_hearing_mobility_link")
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Vitals")
    }
}
