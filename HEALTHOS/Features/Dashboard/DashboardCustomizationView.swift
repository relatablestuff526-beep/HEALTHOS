import SwiftUI

public struct DashboardCustomizationView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var config: DashboardConfiguration = DashboardConfiguration()

    public init() {}

    public var body: some View {
        Form {
            Section("Appearance & Theme") {
                Picker("Theme Mode", selection: $config.appearance) {
                    ForEach(AppAppearance.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .accessibilityIdentifier("appearancePicker")

                Picker("Primary Accent", selection: $config.accent) {
                    ForEach(AccentPalette.allCases) { palette in
                        Text(palette.displayName).tag(palette)
                    }
                }

                Picker("Unit System", selection: $config.unitSystem) {
                    ForEach(UnitSystem.allCases) { unit in
                        Text(unit.displayName).tag(unit)
                    }
                }

                Toggle("Compact Card Density", isOn: $config.compactMode)
            }

            Section("Personal Physiological Targets") {
                Stepper("Age (for HR Zones): \(config.userAgeYears) yrs", value: $config.userAgeYears, in: 10...110)
                Stepper("Daily Hydration: \(Int(config.dailyHydrationTargetML)) mL", value: $config.dailyHydrationTargetML, in: 500...6000, step: 250)
                Stepper("Nightly Sleep: \(String(format: "%.1f", config.dailySleepTargetHours)) hrs", value: $config.dailySleepTargetHours, in: 4.0...12.0, step: 0.5)
                Stepper("Daily Calories: \(Int(config.dailyCalorieTarget)) kcal", value: $config.dailyCalorieTarget, in: 1000...5000, step: 100)
            }

            Section("Dashboard Cards (Toggle & Reorder)") {
                ForEach(config.orderedCards) { card in
                    HStack {
                        Image(systemName: card.sfSymbol)
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                        Toggle(card.displayName, isOn: Binding(
                            get: { !config.hiddenCards.contains(card) },
                            set: { visible in
                                if visible { config.hiddenCards.remove(card) }
                                else { config.hiddenCards.insert(card) }
                            }
                        ))
                    }
                }
                .onMove { from, to in
                    config.orderedCards.move(fromOffsets: from, toOffset: to)
                }
            }

            Section {
                Button("Reset to Default Layout", role: .destructive) {
                    config = DashboardConfiguration()
                }
            }
        }
        .navigationTitle("Customize Dashboard")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                EditButton()
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    store.updateDashboardConfiguration(config)
                    dismiss()
                }
                .accessibilityIdentifier("saveCustomizationButton")
            }
        }
        .onAppear {
            config = store.snapshot.dashboardConfig
        }
    }
}
