import AppIntents
import Foundation

// MARK: - Siri & Shortcuts App Intents

public struct LogHydrationIntent: AppIntent {
    public static var title: LocalizedStringResource = "Log Hydration in HEALTHOS"
    public static var description = IntentDescription("Records a water or beverage intake entry directly into your local encrypted HEALTHOS vault.")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "Amount (mL)", default: 250)
    public var milliliters: Int

    @Parameter(title: "Beverage", default: "Water")
    public var beverage: String

    public init() {}

    public init(milliliters: Int, beverage: String = "Water") {
        self.milliliters = milliliters
        self.beverage = beverage
    }

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let clamped = max(25, min(3000, milliliters))
        let storage = EncryptedVaultStorage()
        var snapshot = (try? storage.loadSnapshot()) ?? HealthVaultSnapshot()
        snapshot.hydrationEntries.insert(
            HydrationEntry(timestamp: Date(), milliliters: Double(clamped), beverageType: beverage, source: .userEntered(enteredAt: Date())),
            at: 0
        )
        try? storage.saveSnapshot(snapshot)
        WidgetBridgeService().publish(snapshot: snapshot)
        return .result(dialog: "Logged \(clamped) mL of \(beverage) in HEALTHOS.")
    }
}

public struct LogBloodPressureIntent: AppIntent {
    public static var title: LocalizedStringResource = "Log Blood Pressure in HEALTHOS"
    public static var description = IntentDescription("Saves a systolic and diastolic blood pressure measurement into HEALTHOS.")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "Systolic (mmHg)", default: 120)
    public var systolic: Int

    @Parameter(title: "Diastolic (mmHg)", default: 80)
    public var diastolic: Int

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        guard (60...260).contains(systolic), (30...160).contains(diastolic) else {
            return .result(dialog: "Please provide valid systolic and diastolic values in mmHg.")
        }
        let storage = EncryptedVaultStorage()
        var snapshot = (try? storage.loadSnapshot()) ?? HealthVaultSnapshot()
        let reading = BloodPressureReading(systolic: systolic, diastolic: diastolic, source: .userEntered(enteredAt: Date()))
        snapshot.bloodPressureReadings.insert(reading, at: 0)
        try? storage.saveSnapshot(snapshot)
        WidgetBridgeService().publish(snapshot: snapshot)
        return .result(dialog: "Recorded \(systolic)/\(diastolic) mmHg (\(reading.category.rawValue)) in HEALTHOS.")
    }
}

public struct HealthSummaryIntent: AppIntent {
    public static var title: LocalizedStringResource = "Get HEALTHOS Summary"
    public static var description = IntentDescription("Returns a privacy-aware summary of your HEALTHOS readiness and daily hydration.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let storage = EncryptedVaultStorage()
        guard let snapshot = try? storage.loadSnapshot() else {
            return .result(dialog: "HEALTHOS has no recorded measurements yet.")
        }
        if snapshot.securitySettings.biometricLockEnabled {
            return .result(dialog: "HEALTHOS is locked with biometric protection. Open the app to view your private health summary.")
        }
        let start = Calendar.current.startOfDay(for: Date())
        let waterML = Int(snapshot.hydrationEntries.filter { $0.timestamp >= start }.reduce(0.0) { $0 + $1.milliliters })
        let activeMeds = snapshot.medications.filter(\.isActive).count
        let scoreText = HealthAnalyticsEngine.computeVitalityScore(snapshot: snapshot).map { "Vitality index \($0)/100." } ?? "No vitality score yet."
        return .result(dialog: "\(scoreText) Today's hydration: \(waterML) mL. Active medications: \(activeMeds).")
    }
}

public struct OpenEmergencyProfileIntent: AppIntent {
    public static var title: LocalizedStringResource = "Open Emergency Medical Profile"
    public static var description = IntentDescription("Opens your offline Emergency Medical Profile (ICE) in HEALTHOS.")
    public static var openAppWhenRun: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .healthOSOpenEmergencyProfile, object: nil)
        return .result()
    }
}

public struct HealthOSShortcutsProvider: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogHydrationIntent(),
            phrases: [
                "Log water in \(.applicationName)",
                "Log hydration in \(.applicationName)"
            ],
            shortTitle: "Log Hydration",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: HealthSummaryIntent(),
            phrases: [
                "Check my health summary in \(.applicationName)",
                "How is my vitality in \(.applicationName)"
            ],
            shortTitle: "Health Summary",
            systemImageName: "waveform.path.ecg"
        )
        AppShortcut(
            intent: OpenEmergencyProfileIntent(),
            phrases: [
                "Open emergency medical profile in \(.applicationName)",
                "Show ICE card in \(.applicationName)"
            ],
            shortTitle: "Emergency Profile",
            systemImageName: "cross.case.fill"
        )
    }
}

public extension Notification.Name {
    static let healthOSOpenEmergencyProfile = Notification.Name("com.healthos.app.openEmergencyProfile")
}
