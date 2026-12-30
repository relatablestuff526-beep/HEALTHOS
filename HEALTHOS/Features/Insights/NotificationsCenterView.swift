import SwiftUI

public struct NotificationsCenterView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var authState: NotificationAuthState = .notDetermined
    @State private var pending: [ScheduledNotificationInfo] = []
    @State private var statusMessage: String?

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 16) {
                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(theme.emerald)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Local Notification Controls", icon: "bell.badge.fill")
                        HStack {
                            Text("iOS Permission Status").font(.subheadline)
                            Spacer()
                            Text(authState.rawValue.capitalized)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(authState == .authorized ? theme.emerald : theme.warningAmber)
                        }

                        Toggle("Mask PHI in Notifications", isOn: Binding(
                            get: { store.snapshot.securitySettings.maskNotificationContent },
                            set: { val in
                                var s = store.snapshot.securitySettings
                                s.maskNotificationContent = val
                                store.updateSecuritySettings(s)
                            }
                        ))

                        HStack(spacing: 10) {
                            Button("Request Permission") {
                                Task {
                                    let ok = (try? await store.notifications.requestAuthorization()) ?? false
                                    statusMessage = ok ? "Notification permission granted." : "Notification permission not granted."
                                    await refresh()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.emerald)

                            Button("Add Hydration Nudge") {
                                Task {
                                    _ = try? await store.notifications.scheduleHydrationReminder(hour: 14, minute: 0)
                                    statusMessage = "Scheduled daily 14:00 hydration check-in."
                                    await refresh()
                                }
                            }
                            .buttonStyle(.bordered)
                            .tint(theme.cyan)
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeaderView("Pending Local Queue (\(pending.count))", icon: "clock.fill")
                            if !pending.isEmpty {
                                Button("Clear All", role: .destructive) {
                                    Task {
                                        await store.notifications.cancelAllNotifications()
                                        await refresh()
                                    }
                                }
                                .font(.caption)
                            }
                        }

                        if pending.isEmpty {
                            Text("No local notifications currently scheduled.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(pending) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.title).font(.subheadline.weight(.semibold))
                                        Text(item.body).font(.caption).foregroundStyle(theme.secondaryText)
                                        Text("\(item.category) · \(item.nextTriggerDescription)").font(.caption2).foregroundStyle(theme.cyan)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        Task {
                                            await store.notifications.cancelNotifications(withIdentifiers: [item.id])
                                            await refresh()
                                        }
                                    } label: { Image(systemName: "xmark.circle") }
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
        .navigationTitle("Notifications")
        .task { await refresh() }
    }

    private func refresh() async {
        authState = await store.notifications.authorizationState()
        pending = await store.notifications.listPendingNotifications()
    }
}
