import SwiftUI

public struct AllergiesImmunizationsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var segment = 0
    @State private var showAddAllergy = false
    @State private var showAddImmunization = false

    @State private var substance = ""
    @State private var allergyCat: AllergyCategory = .medication
    @State private var severity: AllergySeverity = .moderate
    @State private var reaction = ""

    @State private var vaccineName = ""
    @State private var lotNumber = ""
    @State private var doseNumber = 1
    @State private var adminDate = Date()
    @State private var provider = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 14) {
                Picker("Section", selection: $segment) {
                    Text("Allergies (\(store.snapshot.allergies.count))").tag(0)
                    Text("Immunizations (\(store.snapshot.immunizations.count))").tag(1)
                }
                .pickerStyle(.segmented)

                if segment == 0 {
                    if store.snapshot.allergies.isEmpty {
                        EmptyDomainStateView(
                            icon: "exclamationmark.shield",
                            title: "No Allergies Recorded",
                            message: "Document medication, food, or environmental allergies. Severe allergies automatically link to your Emergency Medical Profile.",
                            actionTitle: "Add Allergy"
                        ) { showAddAllergy = true }
                    } else {
                        ForEach(store.snapshot.allergies) { a in
                            HealthCard(accentEdge: a.severity.isCritical ? theme.criticalRed : nil) {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(a.substance).font(.headline)
                                        Text("\(a.category.displayName) · \(a.severity.displayName)")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(theme.color(for: a.severity))
                                        if !a.reaction.isEmpty {
                                            Text("Reaction: \(a.reaction)").font(.caption).foregroundStyle(theme.secondaryText)
                                        }
                                        DataSourceBadge(source: a.source)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteAllergy(id: a.id)
                                    } label: { Image(systemName: "trash").font(.caption) }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                } else {
                    if store.snapshot.immunizations.isEmpty {
                        EmptyDomainStateView(
                            icon: "syringe",
                            title: "No Immunizations Recorded",
                            message: "Maintain a complete offline vaccination ledger including lot numbers, doses, and booster dates.",
                            actionTitle: "Add Immunization"
                        ) { showAddImmunization = true }
                    } else {
                        ForEach(store.snapshot.immunizations.sorted { $0.administeredDate > $1.administeredDate }) { imm in
                            HealthCard {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(imm.vaccineName).font(.headline)
                                        Text("Dose #\(imm.doseNumber) · \(DateFormatter.healthShortDate.string(from: imm.administeredDate))")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(theme.emerald)
                                        if !imm.lotNumber.isEmpty || !imm.provider.isEmpty {
                                            Text("Lot: \(imm.lotNumber) · \(imm.provider)").font(.caption2).foregroundStyle(theme.secondaryText)
                                        }
                                        if let next = imm.nextDueDate {
                                            Text("Next Booster Due: \(DateFormatter.healthShortDate.string(from: next))")
                                                .font(.caption2).foregroundStyle(theme.cyan)
                                        }
                                        DataSourceBadge(source: imm.source)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteImmunization(id: imm.id)
                                    } label: { Image(systemName: "trash").font(.caption) }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Allergies & Vaccines")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if segment == 0 { showAddAllergy = true } else { showAddImmunization = true }
                } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddAllergy) {
            NavigationStack {
                Form {
                    TextField("Substance (e.g., Penicillin, Peanuts)", text: $substance)
                    Picker("Category", selection: $allergyCat) {
                        ForEach(AllergyCategory.allCases) { c in Text(c.displayName).tag(c) }
                    }
                    Picker("Severity", selection: $severity) {
                        ForEach(AllergySeverity.allCases) { s in Text(s.displayName).tag(s) }
                    }
                    TextField("Observed Reaction", text: $reaction)
                }
                .navigationTitle("Add Allergy")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddAllergy = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !substance.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            store.addAllergy(AllergyRecord(substance: substance, category: allergyCat, severity: severity, reaction: reaction))
                            substance = ""; reaction = ""
                            showAddAllergy = false
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showAddImmunization) {
            NavigationStack {
                Form {
                    TextField("Vaccine Name", text: $vaccineName)
                    Stepper("Dose Number: \(doseNumber)", value: $doseNumber, in: 1...10)
                    DatePicker("Administered Date", selection: $adminDate, displayedComponents: .date)
                    TextField("Lot Number", text: $lotNumber)
                    TextField("Provider / Clinic", text: $provider)
                }
                .navigationTitle("Add Immunization")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddImmunization = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !vaccineName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            store.addImmunization(ImmunizationRecord(vaccineName: vaccineName, lotNumber: lotNumber, doseNumber: doseNumber, administeredDate: adminDate, provider: provider))
                            vaccineName = ""; lotNumber = ""; provider = ""
                            showAddImmunization = false
                        }
                    }
                }
            }
        }
    }
}
