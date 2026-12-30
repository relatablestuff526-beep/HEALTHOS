import SwiftUI
import WidgetKit

// MARK: - Shared Widget Model (Mirrors App Group JSON Payload)

struct SharedWidgetPayload: Codable {
    var generatedAt: Date
    var privacyRedacted: Bool
    var isEducationalSample: Bool
    var latestHeartRateBPM: Int?
    var latestSpO2Percent: Int?
    var latestBloodPressureText: String?
    var todayHydrationML: Int
    var hydrationTargetML: Int
    var activeMedicationsCount: Int
    var nextAppointmentTitle: String?
    var vitalityScore: Int?

    static var placeholder: SharedWidgetPayload {
        SharedWidgetPayload(
            generatedAt: Date(),
            privacyRedacted: true,
            isEducationalSample: false,
            latestHeartRateBPM: nil,
            latestSpO2Percent: nil,
            latestBloodPressureText: nil,
            todayHydrationML: 0,
            hydrationTargetML: 2500,
            activeMedicationsCount: 0,
            nextAppointmentTitle: nil,
            vitalityScore: nil
        )
    }
}

struct HealthOSWidgetEntry: TimelineEntry {
    let date: Date
    let payload: SharedWidgetPayload
}

struct HealthOSWidgetProvider: TimelineProvider {
    private static let appGroupID = "group.com.healthos.app"
    private static let snapshotKey = "healthos.widget.snapshot.v1"

    func placeholder(in context: Context) -> HealthOSWidgetEntry {
        HealthOSWidgetEntry(date: Date(), payload: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (HealthOSWidgetEntry) -> Void) {
        completion(HealthOSWidgetEntry(date: Date(), payload: loadPayload()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HealthOSWidgetEntry>) -> Void) {
        let entry = HealthOSWidgetEntry(date: Date(), payload: loadPayload())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadPayload() -> SharedWidgetPayload {
        let defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
        guard let data = defaults.data(forKey: Self.snapshotKey) else {
            return .placeholder
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(SharedWidgetPayload.self, from: data)) ?? .placeholder
    }
}

struct HealthOSWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HealthOSWidgetEntry

    private let emerald = Color(red: 0.063, green: 0.725, blue: 0.506)
    private let cyan = Color(red: 0.024, green: 0.714, blue: 0.831)
    private let violet = Color(red: 0.545, green: 0.361, blue: 0.965)

    var body: some View {
        ZStack {
            Color(red: 0.02, green: 0.03, blue: 0.05)
            if entry.payload.privacyRedacted {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(emerald)
                        Text("HEALTHOS")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    Text("Privacy Shield Active")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Enable widget summary sharing in Privacy & Security to display vitals here.")
                        .font(.caption2)
                        .foregroundStyle(.gray)
                }
                .padding(14)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundStyle(emerald)
                        Text("HEALTHOS")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                        Spacer()
                        if entry.payload.isEducationalSample {
                            Text("SAMPLE")
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .foregroundStyle(.orange)
                                .background(Color.orange.opacity(0.2), in: Capsule())
                        }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("VITALITY")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.gray)
                            Text(entry.payload.vitalityScore.map(String.init) ?? "—")
                                .font(.title2.weight(.bold).monospacedDigit())
                                .foregroundStyle(emerald)
                        }
                        if family != .systemSmall {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("HEART RATE")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.gray)
                                Text(entry.payload.latestHeartRateBPM.map { "\($0) bpm" } ?? "—")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(cyan)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("BP")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.gray)
                                Text(entry.payload.latestBloodPressureText ?? "—")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(violet)
                            }
                        }
                    }

                    Spacer(minLength: 0)

                    HStack {
                        Label("\(entry.payload.todayHydrationML)/\(entry.payload.hydrationTargetML) mL", systemImage: "drop.fill")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(cyan)
                        Spacer()
                        Label("\(entry.payload.activeMedicationsCount) Meds", systemImage: "pills.fill")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(emerald)
                    }
                }
                .padding(14)
            }
        }
        .containerBackground(Color(red: 0.02, green: 0.03, blue: 0.05), for: .widget)
    }
}

struct HealthOSVitalityWidget: Widget {
    let kind: String = "HealthOSVitalityWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HealthOSWidgetProvider()) { entry in
            HealthOSWidgetView(entry: entry)
        }
        .configurationDisplayName("HEALTHOS Telemetry")
        .description("Privacy-first snapshot of your vitality index, hydration, and active medications.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct HEALTHOSWidgetBundle: WidgetBundle {
    var body: some Widget {
        HealthOSVitalityWidget()
    }
}
