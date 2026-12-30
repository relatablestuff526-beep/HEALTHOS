import SwiftUI

public struct MentalWellnessView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false

    @State private var moodScore = 7
    @State private var energyScore = 7
    @State private var stressScore = 4
    @State private var mindfulMinutes = 10
    @State private var selectedEmotions: Set<String> = ["Calm"]
    @State private var title = ""
    @State private var bodyText = ""

    private let emotionOptions = ["Calm", "Focused", "Grateful", "Energized", "Anxious", "Fatigued", "Stressed", "Optimistic"]

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let entries = store.snapshot.moodEntries.sorted { $0.timestamp > $1.timestamp }
        let avgMood = entries.isEmpty ? nil : Double(entries.reduce(0) { $0 + $1.moodScore }) / Double(entries.count)
        let totalMindful = entries.prefix(7).reduce(0) { $0 + $1.mindfulMinutes }

        ScrollView {
            LazyVStack(spacing: 16) {
                HStack(spacing: 12) {
                    MetricTileView(title: "Avg Mood", value: avgMood.map { String(format: "%.1f", $0) } ?? "—", unit: "/10", icon: "face.smiling", tint: theme.emerald)
                    MetricTileView(title: "Recent Mindful", value: "\(totalMindful)", unit: "min", icon: "brain.head.profile", tint: theme.violet)
                }

                if entries.isEmpty {
                    EmptyDomainStateView(
                        icon: "brain.head.profile",
                        title: "Encrypted Wellness Journal",
                        message: "Track mood, energy, stress, and reflections privately. Every journal entry is encrypted at rest with AES-256-GCM.",
                        actionTitle: "New Check-In"
                    ) { showAddSheet = true }
                } else {
                    ForEach(entries) { entry in
                        HealthCard {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(entry.title.isEmpty ? "Wellness Check-In" : entry.title)
                                        .font(.headline)
                                    Spacer()
                                    Text(DateFormatter.healthDateTime.string(from: entry.timestamp))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                HStack(spacing: 12) {
                                    Label("Mood \(entry.moodScore)/10", systemImage: "face.smiling").foregroundStyle(theme.emerald)
                                    Label("Energy \(entry.energyScore)/10", systemImage: "bolt.fill").foregroundStyle(theme.cyan)
                                    Label("Stress \(entry.stressScore)/10", systemImage: "waveform.path.ecg").foregroundStyle(theme.violet)
                                }
                                .font(.caption.weight(.semibold).monospacedDigit())

                                if !entry.emotions.isEmpty {
                                    Text(entry.emotions.joined(separator: " · "))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(theme.cyan)
                                }
                                if !entry.body.isEmpty {
                                    Text(entry.body)
                                        .font(.subheadline)
                                        .foregroundStyle(theme.primaryText.opacity(0.9))
                                }
                                HStack {
                                    DataSourceBadge(source: entry.source)
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteMoodEntry(id: entry.id)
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
        .navigationTitle("Mental Wellness")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Stepper("Mood: \(moodScore)/10", value: $moodScore, in: 1...10)
                    Stepper("Energy: \(energyScore)/10", value: $energyScore, in: 1...10)
                    Stepper("Stress: \(stressScore)/10", value: $stressScore, in: 1...10)
                    Stepper("Mindful Minutes: \(mindfulMinutes) min", value: $mindfulMinutes, in: 0...180, step: 5)
                    Section("Emotions") {
                        ForEach(emotionOptions, id: \.self) { emo in
                            Toggle(emo, isOn: Binding(
                                get: { selectedEmotions.contains(emo) },
                                set: { on in if on { selectedEmotions.insert(emo) } else { selectedEmotions.remove(emo) } }
                            ))
                        }
                    }
                    Section("Private Encrypted Reflection") {
                        TextField("Title", text: $title)
                        TextEditor(text: $bodyText).frame(minHeight: 100)
                    }
                }
                .navigationTitle("New Wellness Check-In")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            store.addMoodEntry(MoodJournalEntry(
                                moodScore: moodScore,
                                energyScore: energyScore,
                                stressScore: stressScore,
                                mindfulMinutes: mindfulMinutes,
                                emotions: Array(selectedEmotions).sorted(),
                                title: title,
                                body: bodyText
                            ))
                            title = ""; bodyText = ""
                            showAddSheet = false
                        }
                    }
                }
            }
        }
    }
}
