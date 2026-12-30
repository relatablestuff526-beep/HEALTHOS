import SwiftUI

public struct WellnessHubView: View {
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

                NavigationLink { FitnessTrackingView() } label: {
                    HubFeatureRow(
                        icon: "figure.run",
                        title: "Fitness Tracking",
                        subtitle: "Workouts, pace, active calories, weekly volume, and HealthKit workout sync",
                        badge: "\(store.snapshot.workouts.count) logs",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wellness_fitness_link")

                NavigationLink { NutritionHydrationView() } label: {
                    HubFeatureRow(
                        icon: "drop.fill",
                        title: "Nutrition & Hydration",
                        subtitle: "Hydration target tracker, quick water logging, macros, and meal ledger",
                        badge: "\(Int(store.todayHydrationML().rounded())) mL",
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wellness_nutrition_link")

                NavigationLink { MentalWellnessView() } label: {
                    HubFeatureRow(
                        icon: "brain.head.profile",
                        title: "Mental Wellness Journaling",
                        subtitle: "Encrypted mood, energy, stress check-ins, emotions, and mindful minutes",
                        badge: "\(store.snapshot.moodEntries.count) entries",
                        tint: theme.violet
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wellness_mental_link")

                NavigationLink { HealthGoalsView() } label: {
                    HubFeatureRow(
                        icon: "target",
                        title: "Health Goals",
                        subtitle: "Multi-domain measurable targets evaluated live from your health data",
                        badge: "\(store.snapshot.goals.filter(\.isActive).count) active",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wellness_goals_link")

                NavigationLink { HearingMobilityView() } label: {
                    HubFeatureRow(
                        icon: "figure.walk.motion",
                        title: "Hearing & Mobility Analytics",
                        subtitle: "NIOSH sound exposure dose and walking gait stability metrics",
                        tint: theme.warningAmber
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Wellness")
    }
}
