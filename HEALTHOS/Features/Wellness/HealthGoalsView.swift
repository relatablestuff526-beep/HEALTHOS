import SwiftUI

public struct HealthGoalsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSheet = false

    @State private var title = ""
    @State private var domain: HealthGoalDomain = .steps
    @State private var targetValueText = "8000"

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let evals = HealthAnalyticsEngine.evaluateGoals(snapshot: store.snapshot)

        ScrollView {
            LazyVStack(spacing: 14) {
                if evals.isEmpty {
                    EmptyDomainStateView(
                        icon: "target",
                        title: "No Active Health Goals",
                        message: "Create SMART targets for daily steps, sleep hours, hydration, workouts, blood pressure, or adherence.",
                        actionTitle: "Create Goal"
                    ) { showAddSheet = true }
                } else {
                    ForEach(evals) { ev in
                        HealthCard(accentEdge: ev.isAchieved ? theme.emerald : nil) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(ev.goal.title).font(.headline)
                                    Spacer()
                                    if ev.isAchieved {
                                        Label("Achieved", systemImage: "checkmark.seal.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(theme.emerald)
                                    }
                                }
                                Text(ev.goal.domain.displayName)
                                    .font(.caption)
                                    .foregroundStyle(theme.cyan)
                                ProgressView(value: ev.progressFraction)
                                    .tint(ev.isAchieved ? theme.emerald : theme.cyan)
                                HStack {
                                    Text(ev.statusText)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(theme.secondaryText)
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteGoal(id: ev.goal.id)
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
        .navigationTitle("Health Goals")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                Form {
                    Picker("Goal Domain", selection: $domain) {
                        ForEach(HealthGoalDomain.allCases) { d in Text(d.displayName).tag(d) }
                    }
                    TextField("Goal Title", text: $title)
                    TextField("Target (\(domain.defaultUnit))", text: $targetValueText).keyboardType(.decimalPad)
                }
                .navigationTitle("New Health Goal")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddSheet = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if let val = Double(targetValueText), val > 0 {
                                let finalTitle = title.trimmingCharacters(in: .whitespaces).isEmpty ? domain.displayName : title
                                store.addGoal(HealthGoal(title: finalTitle, domain: domain, targetValue: val))
                                title = ""
                                showAddSheet = false
                            }
                        }
                    }
                }
            }
        }
    }
}
