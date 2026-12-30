import EventKit
import Foundation
import UserNotifications
import WidgetKit

// MARK: - Local Notifications Service

public struct ScheduledNotificationInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let body: String
    public let category: String
    public let nextTriggerDescription: String
}

public enum NotificationAuthState: String, Sendable {
    case notDetermined
    case denied
    case authorized
    case provisional
}

public protocol NotificationManaging: Sendable {
    func authorizationState() async -> NotificationAuthState
    func requestAuthorization() async throws -> Bool
    func scheduleMedicationReminders(for medication: MedicationItem, privacyMasked: Bool) async throws -> [String]
    func scheduleAppointmentReminder(for appointment: AppointmentItem, minutesBefore: Int, privacyMasked: Bool) async throws -> String
    func scheduleHydrationReminder(hour: Int, minute: Int) async throws -> String
    func listPendingNotifications() async -> [ScheduledNotificationInfo]
    func cancelNotifications(withIdentifiers ids: [String]) async
    func cancelAllNotifications() async
}

public final class LocalNotificationService: NotificationManaging, @unchecked Sendable {
    public init() {}

    public func authorizationState() async -> NotificationAuthState {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .authorized, .ephemeral: return .authorized
        case .provisional: return .provisional
        @unknown default: return .notDetermined
        }
    }

    public func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }

    public func scheduleMedicationReminders(for medication: MedicationItem, privacyMasked: Bool) async throws -> [String] {
        guard medication.isActive, medication.reminderEnabled else { return [] }
        let center = UNUserNotificationCenter.current()
        var createdIDs: [String] = []
        for time in medication.scheduleTimes {
            let identifier = "healthos.med.\(medication.id.uuidString).\(time.hour).\(time.minute)"
            let content = UNMutableNotificationContent()
            if privacyMasked {
                content.title = "HEALTHOS Reminder"
                content.body = "Scheduled medication check-in. Open HEALTHOS to view details."
            } else {
                content.title = "Medication Reminder"
                content.body = "\(medication.name) (\(medication.dosage)) scheduled at \(time.formatted)."
            }
            content.sound = .default
            content.categoryIdentifier = "MEDICATION"

            var comps = DateComponents()
            comps.hour = time.hour
            comps.minute = time.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try await center.add(request)
            createdIDs.append(identifier)
        }
        return createdIDs
    }

    public func scheduleAppointmentReminder(for appointment: AppointmentItem, minutesBefore: Int = 60, privacyMasked: Bool) async throws -> String {
        let identifier = "healthos.appt.\(appointment.id.uuidString)"
        let content = UNMutableNotificationContent()
        if privacyMasked {
            content.title = "Upcoming Health Event"
            content.body = "You have a scheduled health appointment in \(minutesBefore) minutes."
        } else {
            content.title = appointment.title
            content.body = "\(appointment.providerName) · \(appointment.location)"
        }
        content.sound = .default
        content.categoryIdentifier = "APPOINTMENT"

        let fireDate = appointment.date.addingTimeInterval(-Double(minutesBefore * 60))
        let triggerDate = fireDate > Date() ? fireDate : Date().addingTimeInterval(60)
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
        return identifier
    }

    public func scheduleHydrationReminder(hour: Int, minute: Int) async throws -> String {
        let identifier = "healthos.hydration.\(hour).\(minute)"
        let content = UNMutableNotificationContent()
        content.title = "Hydration Check-In"
        content.body = "Log your water intake in HEALTHOS to stay on target."
        content.sound = .default
        content.categoryIdentifier = "HYDRATION"

        var comps = DateComponents()
        comps.hour = max(0, min(23, hour))
        comps.minute = max(0, min(59, minute))
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
        return identifier
    }

    public func listPendingNotifications() async -> [ScheduledNotificationInfo] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.map { req in
            let nextDesc: String
            if let calTrigger = req.trigger as? UNCalendarNotificationTrigger,
               let nextDate = calTrigger.nextTriggerDate() {
                nextDesc = DateFormatter.healthDateTime.string(from: nextDate)
            } else {
                nextDesc = "Scheduled"
            }
            return ScheduledNotificationInfo(
                id: req.identifier,
                title: req.content.title,
                body: req.content.body,
                category: req.content.categoryIdentifier.isEmpty ? "GENERAL" : req.content.categoryIdentifier,
                nextTriggerDescription: nextDesc
            )
        }.sorted { $0.id < $1.id }
    }

    public func cancelNotifications(withIdentifiers ids: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    public func cancelAllNotifications() async {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}

// MARK: - EventKit Calendar & Reminders Service

public enum EcosystemSyncError: Error, LocalizedError, Equatable {
    case calendarPermissionDenied
    case remindersPermissionDenied
    case noDefaultCalendar
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .calendarPermissionDenied: return "Calendar access was denied. Enable in iOS Settings > Privacy > Calendars."
        case .remindersPermissionDenied: return "Reminders access was denied. Enable in iOS Settings > Privacy > Reminders."
        case .noDefaultCalendar: return "No default writable Calendar or Reminders list was found on this device."
        case .saveFailed(let msg): return "Could not sync with EventKit: \(msg)"
        }
    }
}

public protocol CalendarReminderSyncing: Sendable {
    func calendarAccessGranted() -> Bool
    func remindersAccessGranted() -> Bool
    func exportAppointmentToCalendar(_ appointment: AppointmentItem) async throws -> String
    func exportMedicationToReminders(_ medication: MedicationItem) async throws -> String
}

public final class AppleEventKitService: CalendarReminderSyncing, @unchecked Sendable {
    private let eventStore = EKEventStore()

    public init() {}

    public func calendarAccessGranted() -> Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        return status == .fullAccess || status == .writeOnly
    }

    public func remindersAccessGranted() -> Bool {
        EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    }

    public func exportAppointmentToCalendar(_ appointment: AppointmentItem) async throws -> String {
        let granted = try await eventStore.requestFullAccessToEvents()
        guard granted else { throw EcosystemSyncError.calendarPermissionDenied }
        guard let calendar = eventStore.defaultCalendarForNewEvents else {
            throw EcosystemSyncError.noDefaultCalendar
        }

        let event = EKEvent(eventStore: eventStore)
        event.calendar = calendar
        event.title = appointment.title
        event.location = appointment.location
        event.startDate = appointment.date
        event.endDate = appointment.date.addingTimeInterval(Double(appointment.durationMinutes * 60))
        event.notes = "Provider: \(appointment.providerName)\nExported from HEALTHOS"

        do {
            try eventStore.save(event, span: .thisEvent)
            return event.eventIdentifier ?? UUID().uuidString
        } catch {
            throw EcosystemSyncError.saveFailed(HealthLogger.shared.sanitizedErrorDescription(error))
        }
    }

    public func exportMedicationToReminders(_ medication: MedicationItem) async throws -> String {
        let granted = try await eventStore.requestFullAccessToReminders()
        guard granted else { throw EcosystemSyncError.remindersPermissionDenied }
        guard let list = eventStore.defaultCalendarForNewReminders() else {
            throw EcosystemSyncError.noDefaultCalendar
        }

        let reminder = EKReminder(eventStore: eventStore)
        reminder.calendar = list
        reminder.title = "HEALTHOS Medication Check-In"
        reminder.notes = "Frequency: \(medication.frequency.displayName). Open HEALTHOS for dosage details."
        if let firstTime = medication.scheduleTimes.first {
            var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            comps.hour = firstTime.hour
            comps.minute = firstTime.minute
            reminder.dueDateComponents = comps
        }

        do {
            try eventStore.save(reminder, commit: true)
            return reminder.calendarItemIdentifier
        } catch {
            throw EcosystemSyncError.saveFailed(HealthLogger.shared.sanitizedErrorDescription(error))
        }
    }
}

// MARK: - WidgetKit Shared Snapshot Bridge

public final class WidgetBridgeService: @unchecked Sendable {
    public static let appGroupID = "group.com.healthos.app"
    public static let snapshotKey = "healthos.widget.snapshot.v1"

    private let userDefaults: UserDefaults

    public init(suiteName: String = WidgetBridgeService.appGroupID) {
        self.userDefaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func publish(snapshot: HealthVaultSnapshot) {
        let widgetData: WidgetHealthSnapshot
        if !snapshot.securitySettings.shareSummaryWithWidgets {
            widgetData = WidgetHealthSnapshot(
                generatedAt: Date(),
                privacyRedacted: true,
                isEducationalSample: snapshot.educationalSampleEnabled,
                todayHydrationML: 0,
                hydrationTargetML: Int(snapshot.dashboardConfig.dailyHydrationTargetML),
                activeMedicationsCount: 0
            )
        } else {
            let latestHR = snapshot.vitals
                .filter { $0.kind == .heartRate || $0.kind == .restingHeartRate }
                .sorted { $0.timestamp > $1.timestamp }
                .first.map { Int($0.value.rounded()) }
            let latestSpO2 = snapshot.vitals
                .filter { $0.kind == .oxygenSaturation }
                .sorted { $0.timestamp > $1.timestamp }
                .first.map { Int($0.value.rounded()) }
            let latestBP = snapshot.bloodPressureReadings
                .sorted { $0.timestamp > $1.timestamp }
                .first.map { "\($0.systolic)/\($0.diastolic)" }
            let startOfToday = Calendar.current.startOfDay(for: Date())
            let todayHydration = Int(snapshot.hydrationEntries
                .filter { $0.timestamp >= startOfToday }
                .reduce(0.0) { $0 + $1.milliliters }
                .rounded())
            let nextAppt = snapshot.appointments
                .filter { $0.date >= Date() }
                .sorted { $0.date < $1.date }
                .first?.title

            widgetData = WidgetHealthSnapshot(
                generatedAt: Date(),
                privacyRedacted: false,
                isEducationalSample: snapshot.educationalSampleEnabled,
                latestHeartRateBPM: latestHR,
                latestSpO2Percent: latestSpO2,
                latestBloodPressureText: latestBP,
                todayHydrationML: todayHydration,
                hydrationTargetML: Int(snapshot.dashboardConfig.dailyHydrationTargetML),
                activeMedicationsCount: snapshot.medications.filter(\.isActive).count,
                nextAppointmentTitle: nextAppt,
                vitalityScore: HealthAnalyticsEngine.computeVitalityScore(snapshot: snapshot)
            )
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let encoded = try? encoder.encode(widgetData) {
            userDefaults.set(encoded, forKey: Self.snapshotKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    public func readPublishedSnapshot() -> WidgetHealthSnapshot? {
        guard let data = userDefaults.data(forKey: Self.snapshotKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetHealthSnapshot.self, from: data)
    }

    public func clearSnapshot() {
        userDefaults.removeObject(forKey: Self.snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
