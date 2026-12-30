import SwiftUI

public enum RootTab: String, CaseIterable, Hashable {
    case dashboard
    case vitals
    case clinical
    case wellness
    case insights
}

public struct RootNavigationView: View {
    @EnvironmentObject private var store: HealthDataStore
    @EnvironmentObject private var securityManager: SecurityPrivacyManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: RootTab = .dashboard
    @State private var showEmergencySheet = false

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        TabView(selection: $selectedTab) {
            NavigationStack {
                HealthDashboardView(openEmergency: { showEmergencySheet = true })
            }
            .tabItem {
                Label("Dashboard", systemImage: "waveform.path.ecg.rectangle")
            }
            .tag(RootTab.dashboard)
            .accessibilityIdentifier("tab_dashboard")

            NavigationStack {
                VitalsHubView()
            }
            .tabItem {
                Label("Vitals", systemImage: "heart.text.square.fill")
            }
            .tag(RootTab.vitals)
            .accessibilityIdentifier("tab_vitals")

            NavigationStack {
                ClinicalHubView()
            }
            .tabItem {
                Label("Clinical", systemImage: "cross.case.fill")
            }
            .tag(RootTab.clinical)
            .accessibilityIdentifier("tab_clinical")

            NavigationStack {
                WellnessHubView()
            }
            .tabItem {
                Label("Wellness", systemImage: "figure.run.circle.fill")
            }
            .tag(RootTab.wellness)
            .accessibilityIdentifier("tab_wellness")

            NavigationStack {
                InsightsHubView()
            }
            .tabItem {
                Label("Insights", systemImage: "chart.xyaxis.line")
            }
            .tag(RootTab.insights)
            .accessibilityIdentifier("tab_insights")
        }
        .tint(theme.primaryAccent)
        .sheet(isPresented: $showEmergencySheet) {
            NavigationStack {
                EmergencyProfileView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { showEmergencySheet = false }
                        }
                    }
            }
            .environmentObject(store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .healthOSOpenEmergencyProfile)) { _ in
            showEmergencySheet = true
        }
    }
}
