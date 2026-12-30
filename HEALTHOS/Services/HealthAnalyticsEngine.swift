import Foundation

public struct PeriodComparison: Hashable, Sendable {
    public let metricName: String
    public let unit: String
    public let currentAverage: Double
    public let previousAverage: Double
    public let absoluteDelta: Double
    public let percentDelta: Double
    public let currentCount: Int
    public let previousCount: Int
}

public struct CorrelationInsight: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let metricA: String
    public let metricB: String
    public let coefficient: Double
    public let samplePairs: Int
    public let interpretation: String
}

public struct AnomalyFinding: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let metricKind: VitalMetricKind
    public let value: Double
    public let unit: String
    public let zScore: Double
    public let timestamp: Date
    public let description: String
}

public struct GoalEvaluation: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let goal: HealthGoal
    public let currentValue: Double?
    public let progressFraction: Double
    public let isAchieved: Bool
    public let statusText: String
}

/// Cross-domain statistical analytics, correlation engine, anomaly detection, goal tracking, and unified timeline indexer.
public enum HealthAnalyticsEngine {

    // MARK: - Rolling Averages & Period Comparisons

    public static func rollingAverage(
        samples: [VitalSample],
        kind: VitalMetricKind,
        days: Int,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Double? {
        guard days > 0 else { return nil }
        let start = calendar.date(byAdding: .day, value: -days, to: referenceDate) ?? referenceDate
        let matching = samples.filter { $0.kind == kind && $0.timestamp >= start && $0.timestamp <= referenceDate }
        guard !matching.isEmpty else { return nil }
        return matching.reduce(0.0) { $0 + $1.value } / Double(matching.count)
    }

    public static func comparePeriods(
        samples: [VitalSample],
        kind: VitalMetricKind,
        windowDays: Int = 7,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> PeriodComparison? {
        guard windowDays > 0 else { return nil }
        let currentStart = calendar.date(byAdding: .day, value: -windowDays, to: referenceDate) ?? referenceDate
        let previousStart = calendar.date(byAdding: .day, value: -(windowDays * 2), to: referenceDate) ?? referenceDate

        let current = samples.filter { $0.kind == kind && $0.timestamp >= currentStart && $0.timestamp <= referenceDate }
        let previous = samples.filter { $0.kind == kind && $0.timestamp >= previousStart && $0.timestamp < currentStart }
        guard !current.isEmpty, !previous.isEmpty else { return nil }

        let curAvg = current.reduce(0.0) { $0 + $1.value } / Double(current.count)
        let prevAvg = previous.reduce(0.0) { $0 + $1.value } / Double(previous.count)
        let delta = curAvg - prevAvg
        let pct = abs(prevAvg) > 0.0001 ? (delta / prevAvg) * 100.0 : 0.0

        return PeriodComparison(
            metricName: kind.displayName,
            unit: kind.canonicalUnit,
            currentAverage: curAvg,
            previousAverage: prevAvg,
            absoluteDelta: delta,
            percentDelta: pct,
            currentCount: current.count,
            previousCount: previous.count
        )
    }

    // MARK: - Pearson Correlation

    public static func pearsonCorrelation(xs: [Double], ys: [Double]) -> Double? {
        guard xs.count == ys.count, xs.count >= 3 else { return nil }
        let n = Double(xs.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        var numerator = 0.0
        var denomX = 0.0
        var denomY = 0.0
        for i in 0..<xs.count {
            let dx = xs[i] - meanX
            let dy = ys[i] - meanY
            numerator += dx * dy
            denomX += dx * dx
            denomY += dy * dy
        }
        let denom = sqrt(denomX * denomY)
        guard denom > 1e-9 else { return nil }
        return max(-1.0, min(1.0, numerator / denom))
    }

    public static func computeCrossDomainCorrelations(
        snapshot: HealthVaultSnapshot,
        calendar: Calendar = .current
    ) -> [CorrelationInsight] {
        var insights: [CorrelationInsight] = []

        let sleepByDay = Dictionary(grouping: snapshot.sleepSessions) { calendar.startOfDay(for: $0.wakeTime) }
            .mapValues { $0.reduce(0.0) { $0 + ($1.totalSleepMinutes / 60.0) } }

        let hrvByDay = dailyMean(samples: snapshot.vitals, kind: .hrvSDNN, calendar: calendar)
        let rhrByDay = dailyMean(samples: snapshot.vitals, kind: .restingHeartRate, calendar: calendar)
        let moodByDay = Dictionary(grouping: snapshot.moodEntries) { calendar.startOfDay(for: $0.timestamp) }
            .mapValues { entries in Double(entries.reduce(0) { $0 + $1.moodScore }) / Double(entries.count) }
        let hydrationByDay = Dictionary(grouping: snapshot.hydrationEntries) { calendar.startOfDay(for: $0.timestamp) }
            .mapValues { $0.reduce(0.0) { $0 + $1.milliliters } }

        if let insight = buildCorrelation(
            id: "sleep-hrv",
            title: "Sleep Duration vs. HRV",
            metricA: "Sleep (hrs)",
            metricB: "HRV (ms)",
            mapA: sleepByDay,
            mapB: hrvByDay
        ) {
            insights.append(insight)
        }

        if let insight = buildCorrelation(
            id: "sleep-mood",
            title: "Sleep Duration vs. Mood",
            metricA: "Sleep (hrs)",
            metricB: "Mood Score",
            mapA: sleepByDay,
            mapB: moodByDay
        ) {
            insights.append(insight)
        }

        if let insight = buildCorrelation(
            id: "hydration-rhr",
            title: "Hydration vs. Resting HR",
            metricA: "Hydration (mL)",
            metricB: "Resting HR (bpm)",
            mapA: hydrationByDay,
            mapB: rhrByDay
        ) {
            insights.append(insight)
        }

        return insights
    }

    private static func dailyMean(
        samples: [VitalSample],
        kind: VitalMetricKind,
        calendar: Calendar
    ) -> [Date: Double] {
        let filtered = samples.filter { $0.kind == kind }
        return Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.timestamp) }
            .mapValues { items in items.reduce(0.0) { $0 + $1.value } / Double(items.count) }
    }

    private static func buildCorrelation(
        id: String,
        title: String,
        metricA: String,
        metricB: String,
        mapA: [Date: Double],
        mapB: [Date: Double]
    ) -> CorrelationInsight? {
        let commonDays = Set(mapA.keys).intersection(mapB.keys).sorted()
        guard commonDays.count >= 3 else { return nil }
        let xs = commonDays.compactMap { mapA[$0] }
        let ys = commonDays.compactMap { mapB[$0] }
        guard let r = pearsonCorrelation(xs: xs, ys: ys) else { return nil }

        let strength: String
        let absR = abs(r)
        if absR >= 0.65 { strength = "Strong" }
        else if absR >= 0.35 { strength = "Moderate" }
        else { strength = "Weak" }
        let direction = r >= 0 ? "positive" : "inverse"

        return CorrelationInsight(
            id: id,
            title: title,
            metricA: metricA,
            metricB: metricB,
            coefficient: r,
            samplePairs: commonDays.count,
            interpretation: "\(strength) \(direction) association across \(commonDays.count) paired days (r = \(String(format: "%.2f", r)))."
        )
    }

    // MARK: - Z-Score Anomaly Detection

    public static func detectAnomalies(
        in samples: [VitalSample],
        zThreshold: Double = 2.0
    ) -> [AnomalyFinding] {
        let grouped = Dictionary(grouping: samples, by: \.kind)
        var findings: [AnomalyFinding] = []
        for (kind, items) in grouped where items.count >= 5 {
            let mean = items.reduce(0.0) { $0 + $1.value } / Double(items.count)
            let variance = items.reduce(0.0) { $0 + pow($1.value - mean, 2) } / Double(items.count)
            let stdDev = sqrt(variance)
            guard stdDev > 1e-6 else { continue }
            for item in items {
                let z = (item.value - mean) / stdDev
                if abs(z) >= zThreshold {
                    let direction = z > 0 ? "above" : "below"
                    findings.append(AnomalyFinding(
                        id: item.id,
                        metricKind: kind,
                        value: item.value,
                        unit: item.unit,
                        zScore: z,
                        timestamp: item.timestamp,
                        description: "\(kind.displayName) reading of \(String(format: "%.1f", item.value)) \(item.unit) was \(String(format: "%.1f", abs(z)))σ \(direction) your personal baseline (\(String(format: "%.1f", mean)))."
                    ))
                }
            }
        }
        return findings.sorted { $0.timestamp > $1.timestamp }
    }

    // MARK: - Composite Vitality Score (Strictly Data-Driven — Never Fabricated)

    /// Computes a 0–100 composite wellness index from actually present data.
    /// Returns nil when no supporting telemetry exists.
    public static func computeVitalityScore(
        snapshot: HealthVaultSnapshot,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Int? {
        var scores: [Double] = []

        if let latestSleep = snapshot.sleepSessions.sorted(by: { $0.wakeTime > $1.wakeTime }).first {
            let targetMins = snapshot.dashboardConfig.dailySleepTargetHours * 60.0
            let durationScore = min(100, (latestSleep.totalSleepMinutes / max(1, targetMins)) * 100.0)
            let blended = (durationScore * 0.65) + (latestSleep.efficiencyPercent * 0.35)
            scores.append(blended)
        }

        if let hrv = rollingAverage(samples: snapshot.vitals, kind: .hrvSDNN, days: 7, referenceDate: referenceDate, calendar: calendar) {
            scores.append(min(100, max(20, (hrv / 75.0) * 100.0)))
        }

        if let spo2 = rollingAverage(samples: snapshot.vitals, kind: .oxygenSaturation, days: 7, referenceDate: referenceDate, calendar: calendar) {
            let spo2Score = spo2 >= 95 ? 100.0 : max(20, (spo2 - 85.0) * 10.0)
            scores.append(spo2Score)
        }

        if let latestBP = snapshot.bloodPressureReadings.sorted(by: { $0.timestamp > $1.timestamp }).first {
            let bpScore: Double
            switch latestBP.category {
            case .normal: bpScore = 100
            case .elevated: bpScore = 82
            case .stage1Hypertension: bpScore = 65
            case .stage2Hypertension: bpScore = 45
            case .hypertensiveCrisis: bpScore = 20
            }
            scores.append(bpScore)
        }

        if let adherence = HealthCalculations.medicationAdherencePercent(
            medications: snapshot.medications,
            logs: snapshot.medicationDoseLogs,
            days: 7,
            referenceDate: referenceDate,
            calendar: calendar
        ) {
            scores.append(adherence)
        }

        guard !scores.isEmpty else { return nil }
        let avg = scores.reduce(0, +) / Double(scores.count)
        return Int(avg.rounded())
    }

    // MARK: - Goal Evaluation

    public static func evaluateGoals(
        snapshot: HealthVaultSnapshot,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [GoalEvaluation] {
        let startOfToday = calendar.startOfDay(for: referenceDate)
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: referenceDate) ?? referenceDate

        return snapshot.goals.filter(\.isActive).map { goal in
            let current: Double?
            switch goal.domain {
            case .steps:
                let todaySteps = snapshot.vitals
                    .filter { $0.kind == .steps && $0.timestamp >= startOfToday }
                    .reduce(0.0) { $0 + $1.value }
                current = todaySteps > 0 ? todaySteps : nil
            case .sleepHours:
                if let latest = snapshot.sleepSessions.sorted(by: { $0.wakeTime > $1.wakeTime }).first {
                    current = latest.totalSleepMinutes / 60.0
                } else {
                    current = nil
                }
            case .hydrationML:
                let ml = snapshot.hydrationEntries
                    .filter { $0.timestamp >= startOfToday }
                    .reduce(0.0) { $0 + $1.milliliters }
                current = ml > 0 ? ml : nil
            case .activeMinutes:
                let mins = snapshot.workouts
                    .filter { $0.startDate >= weekAgo }
                    .reduce(0.0) { $0 + $1.durationMinutes }
                current = mins > 0 ? mins : nil
            case .systolicBP:
                let recent = snapshot.bloodPressureReadings.filter { $0.timestamp >= weekAgo }
                if !recent.isEmpty {
                    current = Double(recent.reduce(0) { $0 + $1.systolic }) / Double(recent.count)
                } else {
                    current = nil
                }
            case .medicationAdherence:
                current = HealthCalculations.medicationAdherencePercent(
                    medications: snapshot.medications,
                    logs: snapshot.medicationDoseLogs,
                    days: 7,
                    referenceDate: referenceDate,
                    calendar: calendar
                )
            case .mindfulMinutes:
                let mins = snapshot.moodEntries
                    .filter { $0.timestamp >= weekAgo }
                    .reduce(0) { $0 + $1.mindfulMinutes }
                current = mins > 0 ? Double(mins) : nil
            case .workoutsPerWeek:
                let count = snapshot.workouts.filter { $0.startDate >= weekAgo }.count
                current = count > 0 ? Double(count) : nil
            }

            guard let currentValue = current else {
                return GoalEvaluation(
                    id: goal.id,
                    goal: goal,
                    currentValue: nil,
                    progressFraction: 0,
                    isAchieved: false,
                    statusText: "No data recorded yet"
                )
            }

            let progress: Double
            let achieved: Bool
            if goal.isUpperBound {
                achieved = currentValue <= goal.targetValue
                progress = achieved ? 1.0 : max(0, min(1, goal.targetValue / max(1, currentValue)))
            } else {
                achieved = currentValue >= goal.targetValue
                progress = max(0, min(1, currentValue / max(0.0001, goal.targetValue)))
            }

            let formattedCur = currentValue.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", currentValue)
                : String(format: "%.1f", currentValue)
            let formattedTarget = goal.targetValue.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", goal.targetValue)
                : String(format: "%.1f", goal.targetValue)

            return GoalEvaluation(
                id: goal.id,
                goal: goal,
                currentValue: currentValue,
                progressFraction: progress,
                isAchieved: achieved,
                statusText: "\(formattedCur) / \(formattedTarget) \(goal.unit)"
            )
        }
    }

    // MARK: - Unified Health Timeline & Search Index

    public static func buildTimeline(
        snapshot: HealthVaultSnapshot,
        categoryFilter: TimelineCategory? = nil,
        searchQuery: String = ""
    ) -> [TimelineEvent] {
        var events: [TimelineEvent] = []

        for v in snapshot.vitals {
            events.append(TimelineEvent(
                id: "vital-\(v.id.uuidString)",
                timestamp: v.timestamp,
                category: .vital,
                title: v.kind.displayName,
                subtitle: "\(String(format: "%.1f", v.value)) \(v.unit)" + (v.notes.isEmpty ? "" : " · \(v.notes)"),
                source: v.source,
                badgeText: v.unit
            ))
        }

        for bp in snapshot.bloodPressureReadings {
            events.append(TimelineEvent(
                id: "bp-\(bp.id.uuidString)",
                timestamp: bp.timestamp,
                category: .bloodPressure,
                title: "Blood Pressure \(bp.systolic)/\(bp.diastolic) mmHg",
                subtitle: "\(bp.category.rawValue) · \(bp.arm.displayName), \(bp.posture.displayName)",
                source: bp.source,
                badgeText: bp.category.rawValue
            ))
        }

        for s in snapshot.sleepSessions {
            let hrs = s.totalSleepMinutes / 60.0
            events.append(TimelineEvent(
                id: "sleep-\(s.id.uuidString)",
                timestamp: s.wakeTime,
                category: .sleep,
                title: "Sleep Session (\(String(format: "%.1f", hrs))h)",
                subtitle: "Efficiency \(Int(s.efficiencyPercent.rounded()))% · Deep \(Int(s.minutes(for: .deep)))m · REM \(Int(s.minutes(for: .rem)))m",
                source: s.source,
                badgeText: "\(Int(s.efficiencyPercent.rounded()))%"
            ))
        }

        for lab in snapshot.labPanels {
            events.append(TimelineEvent(
                id: "lab-\(lab.id.uuidString)",
                timestamp: lab.collectedAt,
                category: .lab,
                title: lab.panelName,
                subtitle: "\(lab.biomarkers.count) biomarkers · \(lab.abnormalCount) flagged · \(lab.labFacility)",
                source: lab.source,
                badgeText: lab.abnormalCount > 0 ? "\(lab.abnormalCount) Flagged" : "Normal"
            ))
        }

        for log in snapshot.medicationDoseLogs {
            events.append(TimelineEvent(
                id: "dose-\(log.id.uuidString)",
                timestamp: log.loggedTime,
                category: .medication,
                title: "\(log.medicationName) (\(log.status.displayName))",
                subtitle: log.notes.isEmpty ? "Scheduled dose log" : log.notes,
                source: .userEntered(enteredAt: log.loggedTime),
                badgeText: log.status.displayName
            ))
        }

        for rec in snapshot.medicalRecords {
            events.append(TimelineEvent(
                id: "rec-\(rec.id.uuidString)",
                timestamp: rec.recordDate,
                category: .medicalRecord,
                title: rec.title,
                subtitle: "\(rec.category.displayName) · \(rec.providerName.isEmpty ? rec.facilityName : rec.providerName)",
                source: rec.source,
                badgeText: rec.category.displayName
            ))
        }

        for w in snapshot.workouts {
            events.append(TimelineEvent(
                id: "workout-\(w.id.uuidString)",
                timestamp: w.startDate,
                category: .workout,
                title: w.kind.displayName,
                subtitle: "\(HealthCalculations.formattedDuration(seconds: w.durationSeconds)) · \(Int(w.activeCalories.rounded())) kcal",
                source: w.source,
                badgeText: "\(Int(w.activeCalories.rounded())) kcal"
            ))
        }

        for n in snapshot.nutritionEntries {
            events.append(TimelineEvent(
                id: "nutrition-\(n.id.uuidString)",
                timestamp: n.timestamp,
                category: .nutrition,
                title: "\(n.mealKind.displayName): \(n.name)",
                subtitle: "\(Int(n.calories.rounded())) kcal · P \(Int(n.proteinGrams))g · C \(Int(n.carbsGrams))g · F \(Int(n.fatGrams))g",
                source: n.source,
                badgeText: "\(Int(n.calories.rounded())) kcal"
            ))
        }

        for m in snapshot.moodEntries {
            events.append(TimelineEvent(
                id: "mood-\(m.id.uuidString)",
                timestamp: m.timestamp,
                category: .mood,
                title: m.title.isEmpty ? "Wellness Check-In" : m.title,
                subtitle: "Mood \(m.moodScore)/10 · Energy \(m.energyScore)/10 · Stress \(m.stressScore)/10",
                source: m.source,
                badgeText: "\(m.moodScore)/10"
            ))
        }

        for a in snapshot.allergies {
            events.append(TimelineEvent(
                id: "allergy-\(a.id.uuidString)",
                timestamp: a.onsetDate ?? snapshot.updatedAt,
                category: .allergy,
                title: "Allergy: \(a.substance)",
                subtitle: "\(a.severity.displayName) · \(a.reaction)",
                source: a.source,
                badgeText: a.severity.displayName
            ))
        }

        for imm in snapshot.immunizations {
            events.append(TimelineEvent(
                id: "imm-\(imm.id.uuidString)",
                timestamp: imm.administeredDate,
                category: .immunization,
                title: imm.vaccineName,
                subtitle: "Dose #\(imm.doseNumber) · \(imm.provider)",
                source: imm.source,
                badgeText: "Dose \(imm.doseNumber)"
            ))
        }

        for appt in snapshot.appointments {
            events.append(TimelineEvent(
                id: "appt-\(appt.id.uuidString)",
                timestamp: appt.date,
                category: .appointment,
                title: appt.title,
                subtitle: "\(appt.providerName) · \(appt.location)",
                source: appt.source,
                badgeText: appt.specialty
            ))
        }

        if let categoryFilter {
            events = events.filter { $0.category == categoryFilter }
        }

        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !trimmed.isEmpty {
            events = events.filter {
                $0.title.lowercased().contains(trimmed) ||
                $0.subtitle.lowercased().contains(trimmed) ||
                $0.category.displayName.lowercased().contains(trimmed) ||
                $0.source.shortLabel.lowercased().contains(trimmed)
            }
        }

        return events.sorted { $0.timestamp > $1.timestamp }
    }
}
