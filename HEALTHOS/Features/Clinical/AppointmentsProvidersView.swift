import SwiftUI

public struct AppointmentsProvidersView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var segment = 0
    @State private var showAddAppointment = false
    @State private var showAddProvider = false
    @State private var statusBanner: String?

    @State private var apptTitle = ""
    @State private var apptProvider = ""
    @State private var apptSpecialty = ""
    @State private var apptLocation = ""
    @State private var apptDate = Date().addingTimeInterval(86400 * 3)
    @State private var apptNotes = ""

    @State private var provName = ""
    @State private var provSpecialty = ""
    @State private var provClinic = ""
    @State private var provPhone = ""

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        ScrollView {
            LazyVStack(spacing: 14) {
                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(theme.emerald)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.emerald.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                Picker("View", selection: $segment) {
                    Text("Appointments (\(store.snapshot.appointments.count))").tag(0)
                    Text("Care Team (\(store.snapshot.providers.count))").tag(1)
                }
                .pickerStyle(.segmented)

                if segment == 0 {
                    if store.snapshot.appointments.isEmpty {
                        EmptyDomainStateView(
                            icon: "calendar.badge.clock",
                            title: "No Appointments Scheduled",
                            message: "Schedule clinical visits with preparation checklists and one-tap Apple Calendar export.",
                            actionTitle: "Add Appointment"
                        ) { showAddAppointment = true }
                    } else {
                        ForEach(store.snapshot.appointments.sorted { $0.date < $1.date }) { appt in
                            HealthCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(appt.title).font(.headline)
                                        Spacer()
                                        Text(DateFormatter.healthDateTime.string(from: appt.date))
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(theme.cyan)
                                    }
                                    Text("\(appt.providerName) · \(appt.location)")
                                        .font(.caption).foregroundStyle(theme.secondaryText)

                                    if !appt.preparationChecklist.isEmpty {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Preparation Checklist").font(.caption2.weight(.bold)).foregroundStyle(theme.emerald)
                                            ForEach(appt.preparationChecklist) { item in
                                                Button {
                                                    var updated = appt
                                                    if let idx = updated.preparationChecklist.firstIndex(where: { $0.id == item.id }) {
                                                        updated.preparationChecklist[idx].isCompleted.toggle()
                                                        store.updateAppointment(updated)
                                                    }
                                                } label: {
                                                    HStack(spacing: 6) {
                                                        Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                                            .foregroundStyle(item.isCompleted ? theme.emerald : theme.secondaryText)
                                                        Text(item.text)
                                                            .font(.caption)
                                                            .strikethrough(item.isCompleted)
                                                            .foregroundStyle(theme.primaryText)
                                                    }
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                    }

                                    HStack {
                                        Button {
                                            Task {
                                                do {
                                                    let eventID = try await store.eventKit.exportAppointmentToCalendar(appt)
                                                    var updated = appt
                                                    updated.calendarEventIdentifier = eventID
                                                    store.updateAppointment(updated)
                                                    statusBanner = "Exported '\(appt.title)' to Apple Calendar."
                                                } catch {
                                                    statusBanner = error.localizedDescription
                                                }
                                            }
                                        } label: {
                                            Label(appt.calendarEventIdentifier == nil ? "Add to Calendar" : "Synced", systemImage: "calendar.badge.plus")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .buttonStyle(.bordered)
                                        .tint(theme.emerald)
                                        .controlSize(.small)

                                        Spacer()

                                        Button(role: .destructive) {
                                            store.deleteAppointment(id: appt.id)
                                        } label: { Image(systemName: "trash").font(.caption) }
                                        .buttonStyle(.borderless)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    if store.snapshot.providers.isEmpty {
                        EmptyDomainStateView(
                            icon: "stethoscope",
                            title: "No Care Providers Listed",
                            message: "Keep your physicians, specialists, clinics, and portal details organized offline.",
                            actionTitle: "Add Provider"
                        ) { showAddProvider = true }
                    } else {
                        ForEach(store.snapshot.providers) { prov in
                            HealthCard {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(prov.name).font(.headline)
                                        Text("\(prov.specialty) · \(prov.clinicName)").font(.caption).foregroundStyle(theme.cyan)
                                        if !prov.phone.isEmpty {
                                            Text(prov.phone).font(.caption).foregroundStyle(theme.secondaryText)
                                        }
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteProvider(id: prov.id)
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
        .navigationTitle("Appointments & Care")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if segment == 0 { showAddAppointment = true } else { showAddProvider = true }
                } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddAppointment) {
            NavigationStack {
                Form {
                    TextField("Visit Title", text: $apptTitle)
                    TextField("Provider Name", text: $apptProvider)
                    TextField("Specialty", text: $apptSpecialty)
                    TextField("Location / Clinic", text: $apptLocation)
                    DatePicker("Date & Time", selection: $apptDate)
                    TextField("Notes / Questions", text: $apptNotes)
                }
                .navigationTitle("New Appointment")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddAppointment = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !apptTitle.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            store.addAppointment(AppointmentItem(
                                title: apptTitle,
                                providerName: apptProvider,
                                specialty: apptSpecialty,
                                location: apptLocation,
                                date: apptDate,
                                visitNotes: apptNotes
                            ))
                            apptTitle = ""; apptProvider = ""; apptLocation = ""; apptNotes = ""
                            showAddAppointment = false
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showAddProvider) {
            NavigationStack {
                Form {
                    TextField("Provider Name", text: $provName)
                    TextField("Specialty", text: $provSpecialty)
                    TextField("Clinic / Hospital", text: $provClinic)
                    TextField("Phone Number", text: $provPhone).keyboardType(.phonePad)
                }
                .navigationTitle("Add Care Provider")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddProvider = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !provName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            store.addProvider(CareProvider(name: provName, specialty: provSpecialty, clinicName: provClinic, phone: provPhone))
                            provName = ""; provSpecialty = ""; provClinic = ""; provPhone = ""
                            showAddProvider = false
                        }
                    }
                }
            }
        }
    }
}
