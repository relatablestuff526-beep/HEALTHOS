import SwiftUI

public struct InsightsHubView: View {
    @EnvironmentObject private var store: HealthDataStore
    @EnvironmentObject private var securityManager: SecurityPrivacyManager
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 12) {
                NavigationLink { HealthAnalyticsView() } label: {
                    HubFeatureRow(
                        icon: "chart.xyaxis.line",
                        title: "Health Analytics Engine",
                        subtitle: "Rolling 7d/30d trends, period deltas, cross-domain correlations & anomalies",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_analytics_link")

                NavigationLink { UnifiedTimelineView() } label: {
                    HubFeatureRow(
                        icon: "clock.arrow.circlepath",
                        title: "Unified Health Timeline",
                        subtitle: "Chronological searchable ledger across all vitals, labs, meds & records",
                        badge: "\(store.totalRecordCount())",
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_timeline_link")

                NavigationLink { ImportExportView() } label: {
                    HubFeatureRow(
                        icon: "arrow.up.arrow.down.circle.fill",
                        title: "Import, Export & Backups",
                        subtitle: "AES-256 encrypted backups, JSON, CSV, HL7 FHIR R4 import & clinical PDF",
                        tint: theme.violet
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_import_export_link")

                NavigationLink { ResearchLibraryView() } label: {
                    HubFeatureRow(
                        icon: "books.vertical.fill",
                        title: "Research Library",
                        subtitle: "Offline evidence-based clinical guides, AHA/WHO/AASM references & bookmarks",
                        badge: "\(ResearchLibraryCatalog.articles.count) guides",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_research_link")

                NavigationLink { NotificationsCenterView() } label: {
                    HubFeatureRow(
                        icon: "bell.badge.fill",
                        title: "Notifications Center",
                        subtitle: "Privacy-masked reminders, pending queue inspector & hydration nudges",
                        tint: theme.warningAmber
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_notifications_link")

                NavigationLink { PrivacySecurityView() } label: {
                    HubFeatureRow(
                        icon: "lock.shield.fill",
                        title: "Privacy, Security & Ecosystem",
                        subtitle: "Face ID lock, AES-256 vault, HealthKit/Shortcuts/Widgets, audit log & wipe",
                        badge: store.snapshot.securitySettings.biometricLockEnabled ? "Locked" : "Encrypted",
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_privacy_link")

                NavigationLink { DashboardCustomizationView() } label: {
                    HubFeatureRow(
                        icon: "slider.horizontal.3",
                        title: "Dashboard & Appearance",
                        subtitle: "OLED Dark / Light theme, accents, units, targets & card ordering",
                        tint: theme.violet
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("insights_customization_link")
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Insights")
    }
}
