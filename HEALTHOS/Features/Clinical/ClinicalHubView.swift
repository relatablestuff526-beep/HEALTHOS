import SwiftUI

public struct ClinicalHubView: View {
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

                NavigationLink { EmergencyProfileView() } label: {
                    HubFeatureRow(
                        icon: "cross.case.fill",
                        title: "Emergency Medical Profile (ICE)",
                        subtitle: "Offline blood type, critical allergies, active medications, and ICE contacts",
                        badge: store.snapshot.emergencyProfile.bloodType,
                        tint: theme.criticalRed
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_emergency_link")

                NavigationLink { MedicalRecordsView() } label: {
                    HubFeatureRow(
                        icon: "doc.text.magnifyingglass",
                        title: "Medical Records & OCR Vault",
                        subtitle: "Encrypted clinical documents, PDFKit viewer, and Vision on-device OCR",
                        badge: "\(store.snapshot.medicalRecords.count)",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_records_link")

                NavigationLink { LabManagementView() } label: {
                    HubFeatureRow(
                        icon: "testtube.2",
                        title: "Laboratory Management",
                        subtitle: "Biomarker panels, reference ranges, abnormal flags, and unit converter",
                        badge: "\(store.snapshot.labPanels.count) panels",
                        tint: theme.cyan
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_labs_link")

                NavigationLink { MedicationManagementView() } label: {
                    HubFeatureRow(
                        icon: "pills.fill",
                        title: "Medication Management",
                        subtitle: "Schedules, adherence tracking, refill alerts, notifications & Reminders sync",
                        badge: "\(store.snapshot.medications.filter(\.isActive).count) active",
                        tint: theme.violet
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_medications_link")

                NavigationLink { AllergiesImmunizationsView() } label: {
                    HubFeatureRow(
                        icon: "syringe.fill",
                        title: "Allergies & Immunizations",
                        subtitle: "Severity-graded allergies and longitudinal vaccination registry",
                        badge: "\(store.snapshot.allergies.count + store.snapshot.immunizations.count)",
                        tint: theme.warningAmber
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_allergies_link")

                NavigationLink { AppointmentsProvidersView() } label: {
                    HubFeatureRow(
                        icon: "stethoscope",
                        title: "Appointments & Providers",
                        subtitle: "Care team directory, visit prep checklists, and Calendar export",
                        badge: "\(store.snapshot.appointments.count)",
                        tint: theme.emerald
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("clinical_appointments_link")
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Clinical")
    }
}
