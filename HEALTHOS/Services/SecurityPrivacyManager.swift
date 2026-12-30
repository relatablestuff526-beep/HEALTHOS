import Foundation
import LocalAuthentication

public enum BiometryKind: String, Sendable {
    case faceID = "Face ID"
    case touchID = "Touch ID"
    case opticID = "Optic ID"
    case passcode = "Device Passcode"
    case unavailable = "Unavailable"
}

public protocol BiometricAuthenticating: Sendable {
    func availableBiometry() -> BiometryKind
    func authenticate(reason: String) async -> Result<Void, SecurityAuthError>
}

public enum SecurityAuthError: Error, LocalizedError, Equatable {
    case unavailable
    case cancelled
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable: return "Biometric or passcode authentication is not configured on this device."
        case .cancelled: return "Authentication was cancelled."
        case .failed(let msg): return "Authentication failed: \(msg)"
        }
    }
}

public final class LocalBiometricAuthenticator: BiometricAuthenticating, @unchecked Sendable {
    public init() {}

    public func availableBiometry() -> BiometryKind {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            switch context.biometryType {
            case .faceID: return .faceID
            case .touchID: return .touchID
            case .opticID: return .opticID
            default: return .passcode
            }
        }
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            return .passcode
        }
        return .unavailable
    }

    public func authenticate(reason: String) async -> Result<Void, SecurityAuthError> {
        let context = LAContext()
        var authError: NSError?
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        guard context.canEvaluatePolicy(policy, error: &authError) else {
            return .failure(.unavailable)
        }

        do {
            let success = try await context.evaluatePolicy(policy, localizedReason: reason)
            return success ? .success(()) : .failure(.failed("Verification did not succeed."))
        } catch let laError as LAError {
            if laError.code == .userCancel || laError.code == .appCancel || laError.code == .systemCancel {
                return .failure(.cancelled)
            }
            return .failure(.failed("Unable to verify identity."))
        } catch {
            return .failure(.failed("Unable to verify identity."))
        }
    }
}

/// Manages biometric lock state, auto-lock timeouts, and background privacy curtains.
@MainActor
public final class SecurityPrivacyManager: ObservableObject {
    @Published public private(set) var isLocked: Bool = false
    @Published public private(set) var isPrivacyCurtainActive: Bool = false
    @Published public private(set) var lastAuthError: String?

    private let authenticator: BiometricAuthenticating
    private var backgroundTimestamp: Date?

    public init(authenticator: BiometricAuthenticating = LocalBiometricAuthenticator()) {
        self.authenticator = authenticator
    }

    public var biometryKind: BiometryKind {
        authenticator.availableBiometry()
    }

    public func evaluateInitialLock(settings: SecuritySettings) {
        if settings.biometricLockEnabled {
            isLocked = true
        } else {
            isLocked = false
        }
    }

    public func lockNow() {
        isLocked = true
        lastAuthError = nil
    }

    public func handleSceneBackgrounded(settings: SecuritySettings, now: Date = Date()) {
        backgroundTimestamp = now
        if settings.privacyScreenBlurEnabled {
            isPrivacyCurtainActive = true
        }
        if settings.biometricLockEnabled && settings.autoLockSeconds == 0 {
            isLocked = true
        }
    }

    public func handleSceneForegrounded(settings: SecuritySettings, now: Date = Date()) {
        isPrivacyCurtainActive = false
        if settings.biometricLockEnabled, let bg = backgroundTimestamp {
            let elapsed = now.timeIntervalSince(bg)
            if elapsed >= Double(settings.autoLockSeconds) {
                isLocked = true
            }
        }
        backgroundTimestamp = nil
    }

    public func unlock(reason: String = "Unlock HEALTHOS encrypted medical vault") async -> Bool {
        lastAuthError = nil
        let result = await authenticator.authenticate(reason: reason)
        switch result {
        case .success:
            isLocked = false
            HealthLogger.shared.info("Vault unlocked via local authentication", category: "security")
            return true
        case .failure(let error):
            lastAuthError = error.localizedDescription
            HealthLogger.shared.warning("Vault unlock did not complete", category: "security")
            return false
        }
    }

    public func canAccessProtectedContent(settings: SecuritySettings) -> Bool {
        if !settings.biometricLockEnabled { return true }
        return !isLocked
    }
}
