import SwiftUI

public struct NutritionHydrationView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddMeal = false

    @State private var mealName = ""
    @State private var mealKind: MealKind = .lunch
    @State private var calories = "500"
    @State private var protein = "32"
    @State private var carbs = "48"
    @State private var fat = "18"
    @State private var fiber = "8"

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let todayWater = store.todayHydrationML()
        let waterTarget = store.snapshot.dashboardConfig.dailyHydrationTargetML
        let startOfToday = Calendar.current.startOfDay(for: Date())
        let todayMeals = store.snapshot.nutritionEntries.filter { $0.timestamp >= startOfToday }
        let totalP = todayMeals.reduce(0.0) { $0 + $1.proteinGrams }
        let totalC = todayMeals.reduce(0.0) { $0 + $1.carbsGrams }
        let totalF = todayMeals.reduce(0.0) { $0 + $1.fatGrams }

        ScrollView {
            LazyVStack(spacing: 16) {
                // Hydration Card
                HealthCard(accentEdge: theme.cyan) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeaderView("Daily Hydration", icon: "drop.fill")
                        HStack {
                            Text(HealthCalculations.formattedHydration(ml: todayWater, unitSystem: store.snapshot.dashboardConfig.unitSystem))
                                .font(.title2.weight(.bold).monospacedDigit())
                                .foregroundStyle(theme.cyan)
                            Text("/ \(HealthCalculations.formattedHydration(ml: waterTarget, unitSystem: store.snapshot.dashboardConfig.unitSystem))")
                                .font(.subheadline)
                                .foregroundStyle(theme.secondaryText)
                            Spacer()
                            Text("\(Int(min(100, (todayWater / max(1, waterTarget)) * 100)))%")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(theme.emerald)
                        }
                        ProgressView(value: min(1.0, todayWater / max(1, waterTarget)))
                            .tint(theme.cyan)

                        HStack(spacing: 10) {
                            ForEach([250, 500, 750], id: \.self) { amt in
                                Button("+\(amt) mL") {
                                    store.addHydration(milliliters: Double(amt))
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.cyan)
                                .controlSize(.small)
                            }
                        }
                    }
                }

                // Macro Summary
                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Today's Nutrition & Macros", icon: "fork.knife")
                        HStack(spacing: 12) {
                            MetricTileView(title: "Calories", value: "\(Int(store.todayCalories().rounded()))", unit: "kcal", icon: "flame.fill", tint: theme.emerald)
                            MetricTileView(title: "Protein", value: "\(Int(totalP.rounded()))", unit: "g", icon: "bolt.fill", tint: theme.cyan)
                        }
                        HStack(spacing: 12) {
                            MetricTileView(title: "Carbs", value: "\(Int(totalC.rounded()))", unit: "g", icon: "leaf.fill", tint: theme.violet)
                            MetricTileView(title: "Fat", value: "\(Int(totalF.rounded()))", unit: "g", icon: "drop.halffull", tint: theme.warningAmber)
                        }
                    }
                }

                // Meals List
                if store.snapshot.nutritionEntries.isEmpty {
                    EmptyDomainStateView(
                        icon: "fork.knife",
                        title: "No Meals Logged Yet",
                        message: "Track daily calories, protein, carbs, fats, and fiber locally with zero paid nutrition APIs.",
                        actionTitle: "Log Meal"
                    ) { showAddMeal = true }
                } else {
                    HealthCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeaderView("Meal Ledger", icon: "list.bullet")
                            ForEach(store.snapshot.nutritionEntries.sorted { $0.timestamp > $1.timestamp }.prefix(15)) { entry in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("\(entry.mealKind.displayName): \(entry.name)")
                                            .font(.subheadline.weight(.semibold))
                                        Text("\(Int(entry.calories)) kcal · P \(Int(entry.proteinGrams))g · C \(Int(entry.carbsGrams))g · F \(Int(entry.fatGrams))g")
                                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.deleteNutrition(id: entry.id)
                                    } label: { Image(systemName: "trash").font(.caption) }
                                    .buttonStyle(.borderless)
                                }
                                Divider().opacity(0.2)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Nutrition & Hydration")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddMeal = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddMeal) {
            NavigationStack {
                Form {
                    TextField("Meal / Food Name", text: $mealName)
                    Picker("Meal", selection: $mealKind) {
                        ForEach(MealKind.allCases) { m in Text(m.displayName).tag(m) }
                    }
                    TextField("Calories (kcal)", text: $calories).keyboardType(.decimalPad)
                    TextField("Protein (g)", text: $protein).keyboardType(.decimalPad)
                    TextField("Carbohydrates (g)", text: $carbs).keyboardType(.decimalPad)
                    TextField("Fat (g)", text: $fat).keyboardType(.decimalPad)
                    TextField("Fiber (g)", text: $fiber).keyboardType(.decimalPad)
                }
                .navigationTitle("Log Meal")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAddMeal = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard !mealName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            store.addNutrition(NutritionEntry(
                                name: mealName,
                                mealKind: mealKind,
                                calories: Double(calories) ?? 0,
                                proteinGrams: Double(protein) ?? 0,
                                carbsGrams: Double(carbs) ?? 0,
                                fatGrams: Double(fat) ?? 0,
                                fiberGrams: Double(fiber) ?? 0
                            ))
                            mealName = ""
                            showAddMeal = false
                        }
                    }
                }
            }
        }
    }
}
