import SwiftUI

public struct OnboardingView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var isConnectingHealthKit = false

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        ZStack {
            theme.canvasBackground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 16)

                    ZStack {
                        Circle()
                            .fill(theme.heroGradient)
                            .frame(width: 112, height: 112)
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 46, weight: .semibold))
                            .foregroundStyle(theme.emerald)
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 8) {
                        Text("HEALTHOS")
                            .font(.largeTitle.weight(.bold))
                            .tracking(2)
                            .foregroundStyle(theme.primaryText)
                        Text("Local-First Personal Health & Medical Analytics")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }

                    VStack(spacing: 12) {
                        onboardingPillar(
                            icon: "lock.shield.fill",
                            tint: theme.emerald,
                            title: "Encrypted On-Device Vault",
                            detail: "AES-256-GCM encryption, optional Face ID lock, zero accounts, zero external servers."
                        )
                        onboardingPillar(
                            icon: "heart.circle.fill",
                            tint: theme.cyan,
                            title: "Apple Health & Clinical Standards",
                            detail: "Integrate authorized HealthKit telemetry, HL7 FHIR R4 imports, PDF records, and Vision OCR."
                        )
                        onboardingPillar(
                            icon: "checkmark.seal.fill",
                            tint: theme.violet,
                            title: "Zero Fabricated Measurements",
                            detail: "Every value displays its exact provenance: HealthKit, Imported, User Entered, or clearly labeled Educational Sample."
                        )
                    }

                    VStack(spacing: 12) {
                        Button {
                            store.completeOnboarding(enableSampleData: false)
                        } label: {
                            Label("Start Clean Personal Vault", systemImage: "shield.checkered")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(theme.emerald)
                        .accessibilityIdentifier("onboardingStartCleanButton")

                        Button {
                            store.completeOnboarding(enableSampleData: true)
                        } label: {
                            Label("Explore with Educational Sample Data", systemImage: "flask.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)
                        .tint(theme.cyan)
                        .accessibilityIdentifier("onboardingStartSampleButton")

                        if store.healthKit.isHealthDataAvailable {
                            Button {
                                isConnectingHealthKit = true
                                Task {
                                    await store.requestHealthKitAuthorizationAndSync()
                                    isConnectingHealthKit = false
                                    store.completeOnboarding(enableSampleData: false)
                                }
                            } label: {
                                if isConnectingHealthKit {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                } else {
                                    Label("Connect Apple Health & Start", systemImage: "heart.fill")
                                        .font(.subheadline.weight(.medium))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                }
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(theme.primaryAccent)
                            .disabled(isConnectingHealthKit)
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(24)
            }
        }
    }

    private func onboardingPillar(icon: String, tint: Color, title: String, detail: String) -> some View {
        HealthCard {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(tint)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
