import SwiftUI

public struct AppLockOverlayView: View {
    @EnvironmentObject private var store: HealthDataStore
    @EnvironmentObject private var securityManager: SecurityPrivacyManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var isAuthenticating = false

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        ZStack {
            theme.canvasBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(theme.emerald)
                VStack(spacing: 8) {
                    Text("HEALTHOS Vault Locked")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(theme.primaryText)
                    Text("Authenticate with \(securityManager.biometryKind.rawValue) to access encrypted medical records.")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                if let error = securityManager.lastAuthError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(theme.criticalRed)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                Button {
                    isAuthenticating = true
                    Task {
                        _ = await securityManager.unlock()
                        isAuthenticating = false
                    }
                } label: {
                    if isAuthenticating {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Label("Unlock with \(securityManager.biometryKind.rawValue)", systemImage: "faceid")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.emerald)
                .controlSize(.large)
                .padding(.horizontal, 32)
                .disabled(isAuthenticating)
                .accessibilityIdentifier("unlockVaultButton")
            }
            .padding(24)
        }
    }
}

public struct PrivacyCurtainView: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.03, blue: 0.05).ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 44))
                    .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                Text("HEALTHOS")
                    .font(.headline.weight(.bold))
                    .tracking(2)
                    .foregroundStyle(.white)
                Text("Protected View")
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
        }
    }
}
