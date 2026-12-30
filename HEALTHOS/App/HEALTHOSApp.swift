import SwiftUI

@main
struct HEALTHOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store: HealthDataStore
    @StateObject private var securityManager: SecurityPrivacyManager

    init() {
        let args = ProcessInfo.processInfo.arguments
        let storage: EncryptedVaultStorage
        if args.contains("--uitest-ephemeral") {
            let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("HEALTHOS_UITEST_\(UUID().uuidString)", isDirectory: true)
            storage = EncryptedVaultStorage(baseDirectory: tmpDir, keyProvider: EphemeralVaultKeyProvider())
        } else {
            storage = EncryptedVaultStorage()
        }

        let healthStore = HealthDataStore(storage: storage)
        if args.contains("--uitest-sample-data") {
            healthStore.completeOnboarding(enableSampleData: true)
        } else if args.contains("--uitest-skip-onboarding") {
            healthStore.completeOnboarding(enableSampleData: false)
        }

        let secMgr = SecurityPrivacyManager()
        secMgr.evaluateInitialLock(settings: healthStore.snapshot.securitySettings)

        _store = StateObject(wrappedValue: healthStore)
        _securityManager = StateObject(wrappedValue: secMgr)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if !store.snapshot.hasCompletedOnboarding {
                    OnboardingView()
                        .environmentObject(store)
                        .environmentObject(securityManager)
                } else {
                    RootNavigationView()
                        .environmentObject(store)
                        .environmentObject(securityManager)
                }

                if securityManager.isLocked && store.snapshot.securitySettings.biometricLockEnabled {
                    AppLockOverlayView()
                        .environmentObject(store)
                        .environmentObject(securityManager)
                        .transition(.opacity)
                } else if securityManager.isPrivacyCurtainActive {
                    PrivacyCurtainView()
                        .transition(.opacity)
                }
            }
            .preferredColorScheme(store.snapshot.dashboardConfig.appearance.preferredSwiftUIColorScheme)
            .tint(HealthOSTheme(colorScheme: .dark, accent: store.snapshot.dashboardConfig.accent).primaryAccent)
            .onChange(of: scenePhase) { _, newPhase in
                switch newPhase {
                case .background, .inactive:
                    securityManager.handleSceneBackgrounded(settings: store.snapshot.securitySettings)
                case .active:
                    securityManager.handleSceneForegrounded(settings: store.snapshot.securitySettings)
                @unknown default:
                    break
                }
            }
        }
    }
}
