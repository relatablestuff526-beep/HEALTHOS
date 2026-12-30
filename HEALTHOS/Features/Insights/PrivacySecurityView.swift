import SwiftUI

public struct PrivacySecurityView: View {
    @EnvironmentObject private var store: HealthDataStore
    @EnvironmentObject private var securityManager: SecurityPrivacyManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var showWipeConfirm = false
    @State private var statusBanner: String?

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let settings = store.snapshot.securitySettings

        ScrollView {
            LazyVStack(spacing: 16) {
                if let statusBanner {
                    HealthCard(accentEdge: theme.emerald) {
                        Text(statusBanner).font(.caption).foregroundStyle(theme.emerald)
                    }
                }

                // Biometric & Vault Protection
                HealthCard(accentEdge: theme.emerald) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Vault Encryption & Biometric Lock", icon: "lock.shield.fill")
                        HStack {
                            Label("AES-256-GCM Local Vault", systemImage: "checkmark.seal.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.emerald)
                            Spacer()
                            Text("\(store.storage.vaultSizeBytes() / 1024) KB · \(store.storage.storedDocumentCount()) docs")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(theme.secondaryText)
                        }

                        Toggle("Require \(securityManager.biometryKind.rawValue) Lock", isOn: Binding(
                            get: { settings.biometricLockEnabled },
                            set: { on in
                                var s = settings
                                s.biometricLockEnabled = on
                                store.updateSecuritySettings(s)
                            }
                        ))
                        .accessibilityIdentifier("biometricLockToggle")

                        Toggle("Background Privacy Curtain", isOn: Binding(
                            get: { settings.privacyScreenBlurEnabled },
                            set: { on in
                                var s = settings
                                s.privacyScreenBlurEnabled = on
                                store.updateSecuritySettings(s)
                            }
                        ))

                        Toggle("Share Non-Sensitive Summary with Widgets", isOn: Binding(
                            get: { settings.shareSummaryWithWidgets },
                            set: { on in
                                var s = settings
                                s.shareSummaryWithWidgets = on
                                store.updateSecuritySettings(s)
                            }
                        ))

                        if settings.biometricLockEnabled {
                            Button("Lock Vault Now") {
                                securityManager.lockNow()
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.cyan)
                        }
                    }
                }

                // Apple Ecosystem Status (SYS-25)
                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Apple Ecosystem Permissions", icon: "apple.logo")
                        ecosystemRow("HealthKit", status: store.healthKitPermissionState.rawValue.capitalized, tint: theme.emerald)
                        ecosystemRow("Calendar (EventKit)", status: store.eventKit.calendarAccessGranted() ? "Authorized" : "On Demand", tint: theme.cyan)
                        ecosystemRow("Reminders (EventKit)", status: store.eventKit.remindersAccessGranted() ? "Authorized" : "On Demand", tint: theme.violet)
                        ecosystemRow("WidgetKit Extension", status: settings.shareSummaryWithWidgets ? "Active Summary" : "Privacy Shielded", tint: theme.emerald)
                        ecosystemRow("Siri & App Shortcuts", status: "Registered (4 Intents)", tint: theme.cyan)
                        ecosystemRow("Network Telemetry", status: "Zero Outbound Calls", tint: theme.emerald)

                        Button {
                            Task {
                                await store.requestHealthKitAuthorizationAndSync()
                                statusBanner = store.lastSyncMessage ?? store.lastErrorMessage
                            }
                        } label: {
                            Label("Sync / Refresh HealthKit Permissions", systemImage: "heart.text.square.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.emerald)
                    }
                }

                // Educational Sample Mode Control
                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Educational Sample Dataset", icon: "flask.fill")
                        Text("Explore every chart and analytics view using clearly labeled educational sample data, or clear sample items anytime without losing personal records.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        HStack(spacing: 10) {
                            Button("Load Sample Data") {
                                store.enableEducationalSampleData()
                                statusBanner = "Loaded clearly labeled Educational Sample dataset."
                            }
                            .buttonStyle(.bordered)
                            .tint(.orange)

                            Button("Clear Sample Data") {
                                store.clearEducationalSampleData()
                                statusBanner = "Cleared Educational Sample items; personal records untouched."
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.cyan)
                        }
                    }
                }

                // Audit Trail
                HealthCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderView("Security & Data Audit Log", subtitle: "Strictly non-PHI operational history", icon: "list.bullet.rectangle.portrait")
                        ForEach(store.snapshot.auditLog.prefix(15)) { entry in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("[\(entry.category)] \(entry.summary)")
                                        .font(.caption)
                                    Text(DateFormatter.healthDateTime.string(from: entry.timestamp))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            Divider().opacity(0.2)
                        }
                    }
                }

                // Secure Wipe
                HealthCard(accentEdge: theme.criticalRed) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderView("Complete Secure Deletion", icon: "trash.slash.fill")
                        Text("Overwrites encrypted vault files and attachments, rotates the master AES-256 key, clears widgets, and cancels pending notifications.")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        Button("Securely Wipe All Local Data", role: .destructive) {
                            showWipeConfirm = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.criticalRed)
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Privacy & Security")
        .confirmationDialog(
            "Permanently erase all local encrypted HEALTHOS records and rotate encryption keys?",
            isPresented: $showWipeConfirm,
            titleVisibility: .visible
        ) {
            Button("Securely Wipe Everything", role: .destructive) {
                Task {
                    await store.secureWipeAllData()
                    statusBanner = "Secure wipe completed and encryption key rotated."
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func ecosystemRow(_ name: String, status: String, tint: Color) -> some View {
        HStack {
            Text(name).font(.subheadline)
            Spacer()
            Text(status)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
        }
    }
}
