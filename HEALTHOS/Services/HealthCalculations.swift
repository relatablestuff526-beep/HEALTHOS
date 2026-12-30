import Foundation

/// Physiological, clinical, and unit conversion calculations for HEALTHOS.
public enum HealthCalculations {

    // MARK: - Unit Conversions

    public static func kgToPounds(_ kg: Double) -> Double { kg * 2.2046226218 }
    public static func poundsToKg(_ lb: Double) -> Double { lb / 2.2046226218 }

    public static func cmToInches(_ cm: Double) -> Double { cm / 2.54 }
    public static func inchesToCm(_ inches: Double) -> Double { inches * 2.54 }

    public static func celsiusToFahrenheit(_ c: Double) -> Double { (c * 9.0 / 5.0) + 32.0 }
    public static func fahrenheitToCelsius(_ f: Double) -> Double { (f - 32.0) * 5.0 / 9.0 }

    public static func mlToFluidOunces(_ ml: Double) -> Double { ml / 29.5735295625 }
    public static func fluidOuncesToMl(_ oz: Double) -> Double { oz * 29.5735295625 }

    public static func kmToMiles(_ km: Double) -> Double { km * 0.6213711922 }
    public static func milesToKm(_ miles: Double) -> Double { miles / 0.6213711922 }

    public static func metersPerSecondToMPH(_ mps: Double) -> Double { mps * 2.2369362921 }

    /// Glucose conversion: mg/dL <-> mmol/L (factor 18.0182)
    public static func glucoseMgDLToMmolL(_ mgDL: Double) -> Double { mgDL / 18.0182 }
    public static func glucoseMmolLToMgDL(_ mmolL: Double) -> Double { mmolL * 18.0182 }

    /// Cholesterol (Total, LDL, HDL) conversion: mg/dL <-> mmol/L (factor 38.67)
    public static func cholesterolMgDLToMmolL(_ mgDL: Double) -> Double { mgDL / 38.67 }
    public static func cholesterolMmolLToMgDL(_ mmolL: Double) -> Double { mmolL * 38.67 }

    /// BMI calculation (kg / m^2)
    public static func bmi(weightKG: Double, heightCM: Double) -> Double? {
        guard weightKG > 0, heightCM > 30 else { return nil }
        let meters = heightCM / 100.0
        return weightKG / (meters * meters)
    }

    // MARK: - Cardiac Analytics

    public struct HeartRateZone: Identifiable, Hashable, Sendable {
        public let id: Int
        public let name: String
        public let lowerBPM: Int
        public let upperBPM: Int
        public let intensityDescription: String
    }

    /// Tanaka maximum heart rate estimation: 208 - 0.7 * age
    public static func estimatedMaxHeartRate(ageYears: Int) -> Int {
        let clampedAge = max(10, min(115, ageYears))
        return Int((208.0 - 0.7 * Double(clampedAge)).rounded())
    }

    /// Karvonen heart rate reserve training zones (Zones 1–5)
    public static func heartRateZones(ageYears: Int, restingHR: Double = 60) -> [HeartRateZone] {
        let maxHR = Double(estimatedMaxHeartRate(ageYears: ageYears))
        let rhr = max(35, min(110, restingHR))
        let reserve = max(20, maxHR - rhr)
        let bands: [(Int, String, Double, Double, String)] = [
            (1, "Zone 1 · Recovery", 0.50, 0.60, "Warm-up & active recovery"),
            (2, "Zone 2 · Aerobic Base", 0.60, 0.70, "Endurance & mitochondrial efficiency"),
            (3, "Zone 3 · Tempo", 0.70, 0.80, "Aerobic capacity & stamina"),
            (4, "Zone 4 · Lactate Threshold", 0.80, 0.90, "High-intensity sustained output"),
            (5, "Zone 5 · VO₂ Max Peak", 0.90, 1.00, "Maximum anaerobic power")
        ]
        return bands.map { id, name, lowPct, highPct, desc in
            HeartRateZone(
                id: id,
                name: name,
                lowerBPM: Int((rhr + reserve * lowPct).rounded()),
                upperBPM: Int((rhr + reserve * highPct).rounded()),
                intensityDescription: desc
            )
        }
    }

    public static func heartRateRhythmAssessment(bpm: Double, isResting: Bool) -> String {
        if bpm < 50 { return isResting ? "Low Resting HR (Athletic / Bradycardia Range)" : "Bradycardia Range (<50 bpm)" }
        if bpm <= 100 { return isResting ? "Normal Resting Range (50–100 bpm)" : "Normal Sinus Range" }
        if bpm <= 120 { return isResting ? "Elevated Resting HR (>100 bpm)" : "Moderate Activity Range" }
        return isResting ? "High Resting HR — Tachycardia Threshold" : "High Exertion Range"
    }

    // MARK: - Respiratory Health

    public enum SpO2Classification: String, Sendable {
        case normal = "Normal (95–100%)"
        case borderline = "Borderline (92–94%)"
        case lowHypoxemia = "Low / Hypoxemia (<92%)"
    }

    public static func classifySpO2(_ percent: Double) -> SpO2Classification {
        if percent >= 95.0 { return .normal }
        if percent >= 92.0 { return .borderline }
        return .lowHypoxemia
    }

    public static func classifyRespiratoryRate(_ breathsPerMin: Double) -> String {
        if breathsPerMin < 12 { return "Below Typical Adult Rest (<12 br/min)" }
        if breathsPerMin <= 20 { return "Normal Adult Resting (12–20 br/min)" }
        return "Elevated Respiratory Rate (>20 br/min)"
    }

    // MARK: - Sleep Intelligence

    /// Cumulative sleep debt in hours across sessions compared to nightly target.
    /// Positive value indicates sleep deficit; 0 indicates target met or exceeded.
    public static func sleepDebtHours(sessions: [SleepSession], targetHoursPerNight: Double) -> Double {
        guard !sessions.isEmpty, targetHoursPerNight > 0 else { return 0 }
        let totalTarget = Double(sessions.count) * targetHoursPerNight
        let totalActual = sessions.reduce(0.0) { $0 + ($1.totalSleepMinutes / 60.0) }
        return max(0, totalTarget - totalActual)
    }

    /// Bedtime consistency score (0–100) using circular variance of bedtime minutes-since-midnight.
    public static func sleepConsistencyScore(sessions: [SleepSession], calendar: Calendar = .current) -> Double {
        guard sessions.count >= 2 else { return sessions.isEmpty ? 0 : 100 }
        var sumSin = 0.0
        var sumCos = 0.0
        for session in sessions {
            let comps = calendar.dateComponents([.hour, .minute], from: session.bedtime)
            let minutes = Double((comps.hour ?? 0) * 60 + (comps.minute ?? 0))
            let angle = (minutes / 1440.0) * 2.0 * .pi
            sumSin += sin(angle)
            sumCos += cos(angle)
        }
        let n = Double(sessions.count)
        let r = sqrt(pow(sumSin / n, 2) + pow(sumCos / n, 2))
        return max(0, min(100, r * 100.0))
    }

    // MARK: - Hearing Health (WHO / NIOSH 85 dBA reference, 3 dB exchange rate)

    /// Maximum recommended continuous exposure duration in hours at a given dBA level (NIOSH standard).
    public static func safeNoiseExposureHours(decibelsA: Double) -> Double {
        if decibelsA <= 70 { return 24.0 }
        let hours = 8.0 * pow(2.0, (85.0 - decibelsA) / 3.0)
        return min(24.0, max(0.01, hours))
    }

    /// Daily noise dose percentage for an exposure of `durationHours` at `decibelsA`.
    public static func dailyNoiseDosePercent(decibelsA: Double, durationHours: Double) -> Double {
        guard durationHours > 0 else { return 0 }
        let allowed = safeNoiseExposureHours(decibelsA: decibelsA)
        return (durationHours / allowed) * 100.0
    }

    public static func hearingExposureCategory(decibelsA: Double) -> String {
        if decibelsA < 75 { return "Safe Ambient Level" }
        if decibelsA < 85 { return "Moderate — Monitor Duration" }
        if decibelsA < 95 { return "Loud — Protection Recommended" }
        return "Hazardous — Immediate Limit Required"
    }

    // MARK: - Mobility Analytics

    /// Composite gait stability index (0–100) from walking speed (m/s), asymmetry (%), and double support time (%).
    public static func gaitStabilityScore(
        walkingSpeedMPS: Double?,
        asymmetryPercent: Double?,
        doubleSupportPercent: Double?
    ) -> Double? {
        var components: [Double] = []
        if let speed = walkingSpeedMPS {
            // Typical healthy adult speed ~1.2–1.4 m/s
            let speedScore = min(100, max(0, (speed / 1.35) * 100.0))
            components.append(speedScore)
        }
        if let asym = asymmetryPercent {
            // Ideal asymmetry <= 2%, concerning >= 15%
            let asymScore = min(100, max(0, 100.0 - (asym * 5.0)))
            components.append(asymScore)
        }
        if let ds = doubleSupportPercent {
            // Ideal double support 20–30%, higher indicates cautious gait
            let penalty = max(0, ds - 28.0) * 4.0
            let dsScore = min(100, max(0, 100.0 - penalty))
            components.append(dsScore)
        }
        guard !components.isEmpty else { return nil }
        return components.reduce(0, +) / Double(components.count)
    }

    // MARK: - Medication Adherence

    public static func medicationAdherencePercent(
        medications: [MedicationItem],
        logs: [MedicationDoseLog],
        days: Int = 7,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> Double? {
        let scheduledMeds = medications.filter { $0.isActive && $0.frequency.expectedDailyDoses > 0 }
        guard !scheduledMeds.isEmpty, days > 0 else { return nil }

        let cutoff = calendar.date(byAdding: .day, value: -days, to: referenceDate) ?? referenceDate
        var expectedTotal = 0.0
        for med in scheduledMeds {
            let effectiveStart = max(cutoff, med.startDate)
            let activeDays = max(1.0, ceil(referenceDate.timeIntervalSince(effectiveStart) / 86400.0))
            let clampedDays = min(Double(days), activeDays)
            expectedTotal += clampedDays * med.frequency.expectedDailyDoses
        }
        guard expectedTotal > 0 else { return nil }

        let activeIDs = Set(scheduledMeds.map(\.id))
        let takenCount = logs.filter {
            activeIDs.contains($0.medicationID) &&
            $0.loggedTime >= cutoff &&
            $0.loggedTime <= referenceDate &&
            ($0.status == .taken || $0.status == .late)
        }.count

        return min(100.0, (Double(takenCount) / expectedTotal) * 100.0)
    }

    // MARK: - Formatting Helpers

    public static func formattedDuration(seconds: Double) -> String {
        let total = Int(max(0, seconds).rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return "\(h)h \(m)m" }
        if m > 0 { return "\(m)m \(s)s" }
        return "\(s)s"
    }

    public static func formattedHydration(ml: Double, unitSystem: UnitSystem) -> String {
        switch unitSystem {
        case .metric:
            return "\(Int(ml.rounded())) mL"
        case .imperial:
            return String(format: "%.1f fl oz", mlToFluidOunces(ml))
        }
    }

    public static func formattedDistance(meters: Double, unitSystem: UnitSystem) -> String {
        let km = meters / 1000.0
        switch unitSystem {
        case .metric:
            return String(format: "%.2f km", km)
        case .imperial:
            return String(format: "%.2f mi", kmToMiles(km))
        }
    }

    public static func formattedWeight(kg: Double, unitSystem: UnitSystem) -> String {
        switch unitSystem {
        case .metric:
            return String(format: "%.1f kg", kg)
        case .imperial:
            return String(format: "%.1f lb", kgToPounds(kg))
        }
    }
}
