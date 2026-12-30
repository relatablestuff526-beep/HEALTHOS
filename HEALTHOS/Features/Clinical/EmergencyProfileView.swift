import SwiftUI

public struct EmergencyProfileView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showEditSheet = false
    @State private var profile: EmergencyMedicalProfile = EmergencyMedicalProfile()
    @State private var conditionsText = ""
    @State private var contactName = ""
    @State private var contactRel = ""
    @State private var contactPhone = ""
    @State private var exportedPDFURL: URL?

    private let bloodTypes = ["Unknown", "O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"]

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        let ice = store.snapshot.emergencyProfile
        let criticalAllergies = store.snapshot.allergies.filter { $0.isActive }
        let criticalMeds = store.snapshot.medications.filter { $0.isActive && $0.isCriticalForEmergency }

        ScrollView {
            LazyVStack(spacing: 16) {
                HealthCard(accentEdge: theme.criticalRed) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("IN CASE OF EMERGENCY (OFFLINE)", systemImage: "cross.case.fill")
                                .font(.caption.weight(.black))
                                .foregroundStyle(theme.criticalRed)
                            Spacer()
                            Text(ice.bloodType)
                                .font(.title2.weight(.black))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .foregroundStyle(.white)
                                .background(theme.criticalRed, in: Capsule())
                        }
                        Text(ice.fullName.isEmpty ? "Emergency Profile Not Configured" : ice.fullName)
                            .font(.title2.weight(.bold))
                        HStack(spacing: 14) {
                            Label("Organ Donor: \(ice.organDonor ? "Yes" : "No")", systemImage: "heart.circle")
                            if let w = ice.weightKG {
                                Label(HealthCalculations.formattedWeight(kg: w, unitSystem: store.snapshot.dashboardConfig.unitSystem), systemImage: "scalemass")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderView("Active Allergies (Live-Linked)", icon: "exclamationmark.shield.fill")
                        if criticalAllergies.isEmpty {
                            Text("No active allergies listed.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(criticalAllergies) { a in
                                HStack {
                                    Text(a.substance).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(a.severity.displayName)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(theme.color(for: a.severity))
                                }
                            }
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderView("Critical Medications & Conditions", icon: "pills.fill")
                        if criticalMeds.isEmpty && ice.medicalConditions.isEmpty {
                            Text("No critical emergency medications or conditions specified.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(criticalMeds) { m in
                                Text("• \(m.name) (\(m.dosage)) — \(m.frequency.displayName)").font(.subheadline)
                            }
                            ForEach(ice.medicalConditions, id: \.self) { cond in
                                Text("• Condition: \(cond)").font(.subheadline)
                            }
                        }
                        if !ice.additionalCriticalNotes.isEmpty {
                            Text(ice.additionalCriticalNotes).font(.caption).foregroundStyle(theme.warningAmber)
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderView("Emergency Contacts", icon: "phone.fill")
                        if ice.contacts.isEmpty {
                            Text("Add at least one ICE contact so responders know who to reach.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(ice.contacts) { contact in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(contact.name) (\(contact.relationship))").font(.subheadline.weight(.semibold))
                                        Text(contact.phone).font(.caption).foregroundStyle(theme.emerald)
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("iOS Platform Transparency", systemImage: "info.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.cyan)
                        Text("Apple iOS does not expose a public API to read or modify the system Lock Screen Medical ID. Keep your iOS Health Medical ID updated alongside this offline HEALTHOS Emergency Profile.")
                            .font(.caption2)
                            .foregroundStyle(theme.secondaryText)
                    }
                }

                if let pdfURL = exportedPDFURL {
                    ShareLink(item: pdfURL) {
                        Label("Share Printable Clinical & ICE PDF", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.emerald)
                } else {
                    Button {
                        let pdfData = store.importExport.generateClinicalSummaryPDF(snapshot: store.snapshot)
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("HEALTHOS-Emergency-Summary.pdf")
                        try? pdfData.write(to: url, options: [.atomic, .completeFileProtection])
                        exportedPDFURL = url
                    } label: {
                        Label("Generate Printable ICE PDF", systemImage: "doc.richtext")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(theme.cyan)
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Emergency Profile")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    profile = store.snapshot.emergencyProfile
                    conditionsText = profile.medicalConditions.joined(separator: ", ")
                    if let first = profile.contacts.first {
                        contactName = first.name; contactRel = first.relationship; contactPhone = first.phone
                    }
                    showEditSheet = true
                }
                .accessibilityIdentifier("editEmergencyProfileButton")
            }
        }
        .sheet(isPresented: $showEditSheet) {
            NavigationStack {
                Form {
                    Section("Identity") {
                        TextField("Full Name", text: $profile.fullName)
                        Picker("Blood Type", selection: $profile.bloodType) {
                            ForEach(bloodTypes, id: \.self) { Text($0).tag($0) }
                        }
                        Toggle("Organ Donor", isOn: $profile.organDonor)
                    }
                    Section("Medical Context") {
                        TextField("Conditions (comma separated)", text: $conditionsText)
                        TextField("Primary Physician", text: $profile.primaryPhysician)
                        TextField("Additional Critical Notes", text: $profile.additionalCriticalNotes)
                    }
                    Section("Primary Emergency Contact") {
                        TextField("Contact Name", text: $contactName)
                        TextField("Relationship", text: $contactRel)
                        TextField("Phone Number", text: $contactPhone).keyboardType(.phonePad)
                    }
                }
                .navigationTitle("Edit Emergency Profile")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showEditSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            profile.medicalConditions = conditionsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                            if !contactName.trimmingCharacters(in: .whitespaces).isEmpty {
                                profile.contacts = [EmergencyContact(name: contactName, relationship: contactRel, phone: contactPhone, isPrimary: true)]
                            }
                            store.updateEmergencyProfile(profile)
                            showEditSheet = false
                        }
                    }
                }
            }
        }
    }
}
