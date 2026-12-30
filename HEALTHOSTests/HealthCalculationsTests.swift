import XCTest
@testable import HEALTHOS

final class HealthCalculationsTests: XCTestCase {

    func testUnitConversionsAccuracy() {
        XCTAssertEqual(HealthCalculations.kgToPounds(70.0), 154.3236, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.poundsToKg(154.3236), 70.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.cmToInches(177.8), 70.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.inchesToCm(70.0), 177.8, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.celsiusToFahrenheit(37.0), 98.6, accuracy: 0.05)
        XCTAssertEqual(HealthCalculations.fahrenheitToCelsius(98.6), 37.0, accuracy: 0.05)
        XCTAssertEqual(HealthCalculations.mlToFluidOunces(295.735), 10.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.kmToMiles(10.0), 6.2137, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.glucoseMgDLToMmolL(180.182), 10.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.cholesterolMgDLToMmolL(193.35), 5.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.bmi(weightKG: 75, heightCM: 175) ?? 0, 24.49, accuracy: 0.05)
        XCTAssertNil(HealthCalculations.bmi(weightKG: 0, heightCM: 175))
    }

    func testCardiacZonesAndRhythm() {
        XCTAssertEqual(HealthCalculations.estimatedMaxHeartRate(ageYears: 40), 180)
        let zones = HealthCalculations.heartRateZones(ageYears: 40, restingHR: 60)
        XCTAssertEqual(zones.count, 5)
        XCTAssertEqual(zones[0].lowerBPM, 120)
        XCTAssertEqual(zones[0].upperBPM, 132)
        XCTAssertEqual(zones[4].upperBPM, 180)
        XCTAssertTrue(HealthCalculations.heartRateRhythmAssessment(bpm: 44, isResting: false).contains("Bradycardia"))
        XCTAssertTrue(HealthCalculations.heartRateRhythmAssessment(bpm: 130, isResting: true).contains("Tachycardia"))
    }

    func testBloodPressureClassificationAndHemodynamics() {
        let normal = BloodPressureReading(systolic: 116, diastolic: 74)
        XCTAssertEqual(normal.category, .normal)
        XCTAssertEqual(normal.pulsePressure, 42)
        XCTAssertEqual(normal.meanArterialPressure, 88.0, accuracy: 0.1)

        XCTAssertEqual(BloodPressureReading(systolic: 125, diastolic: 76).category, .elevated)
        XCTAssertEqual(BloodPressureReading(systolic: 134, diastolic: 82).category, .stage1Hypertension)
        XCTAssertEqual(BloodPressureReading(systolic: 146, diastolic: 92).category, .stage2Hypertension)
        XCTAssertEqual(BloodPressureReading(systolic: 185, diastolic: 122).category, .hypertensiveCrisis)
    }

    func testRespiratoryClassifications() {
        XCTAssertEqual(HealthCalculations.classifySpO2(98), .normal)
        XCTAssertEqual(HealthCalculations.classifySpO2(93), .borderline)
        XCTAssertEqual(HealthCalculations.classifySpO2(88), .lowHypoxemia)
        XCTAssertTrue(HealthCalculations.classifyRespiratoryRate(15).contains("Normal"))
        XCTAssertTrue(HealthCalculations.classifyRespiratoryRate(24).contains("Elevated"))
    }

    func testSleepEfficiencyDebtAndConsistency() {
        let cal = Calendar.current
        let base = Date()
        let bed1 = cal.date(bySettingHour: 23, minute: 0, second: 0, of: base)!
        let wake1 = bed1.addingTimeInterval(7 * 3600)
        let s1 = SleepSession(bedtime: bed1, wakeTime: wake1, segments: [
            SleepStageSegment(stage: .core, startDate: bed1, endDate: bed1.addingTimeInterval(4 * 3600)),
            SleepStageSegment(stage: .deep, startDate: bed1.addingTimeInterval(4 * 3600), endDate: bed1.addingTimeInterval(5.5 * 3600)),
            SleepStageSegment(stage: .rem, startDate: bed1.addingTimeInterval(5.5 * 3600), endDate: bed1.addingTimeInterval(6.5 * 3600)),
            SleepStageSegment(stage: .awake, startDate: bed1.addingTimeInterval(6.5 * 3600), endDate: wake1)
        ])
        XCTAssertEqual(s1.totalSleepMinutes, 390, accuracy: 0.5)
        XCTAssertEqual(s1.efficiencyPercent, (390.0 / 420.0) * 100.0, accuracy: 0.2)

        let bed2 = cal.date(byAdding: .day, value: -1, to: bed1)!
        let s2 = SleepSession(bedtime: bed2, wakeTime: bed2.addingTimeInterval(7 * 3600))
        let debt = HealthCalculations.sleepDebtHours(sessions: [s1, s2], targetHoursPerNight: 8.0)
        XCTAssertEqual(debt, 2.5, accuracy: 0.05)

        let consistency = HealthCalculations.sleepConsistencyScore(sessions: [s1, s2], calendar: cal)
        XCTAssertGreaterThan(consistency, 98.0)
    }

    func testHearingNoiseDoseNIOSH3dBExchange() {
        XCTAssertEqual(HealthCalculations.safeNoiseExposureHours(decibelsA: 85), 8.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.safeNoiseExposureHours(decibelsA: 88), 4.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.safeNoiseExposureHours(decibelsA: 91), 2.0, accuracy: 0.01)
        XCTAssertEqual(HealthCalculations.dailyNoiseDosePercent(decibelsA: 88, durationHours: 2.0), 50.0, accuracy: 0.5)
    }

    func testGaitStabilityAndLabFlags() {
        let score = HealthCalculations.gaitStabilityScore(walkingSpeedMPS: 1.35, asymmetryPercent: 1.0, doubleSupportPercent: 25.0)
        XCTAssertNotNil(score)
        XCTAssertGreaterThan(score ?? 0, 95.0)

        XCTAssertEqual(LabBiomarker(name: "K+", value: 2.4, unit: "mmol/L", referenceLow: 3.5, referenceHigh: 5.1, criticalLow: 2.5, criticalHigh: 6.5).flag, .criticalLow)
        XCTAssertEqual(LabBiomarker(name: "K+", value: 3.1, unit: "mmol/L", referenceLow: 3.5, referenceHigh: 5.1, criticalLow: 2.5, criticalHigh: 6.5).flag, .low)
        XCTAssertEqual(LabBiomarker(name: "K+", value: 4.2, unit: "mmol/L", referenceLow: 3.5, referenceHigh: 5.1, criticalLow: 2.5, criticalHigh: 6.5).flag, .normal)
        XCTAssertEqual(LabBiomarker(name: "K+", value: 5.6, unit: "mmol/L", referenceLow: 3.5, referenceHigh: 5.1, criticalLow: 2.5, criticalHigh: 6.5).flag, .high)
        XCTAssertEqual(LabBiomarker(name: "K+", value: 6.8, unit: "mmol/L", referenceLow: 3.5, referenceHigh: 5.1, criticalLow: 2.5, criticalHigh: 6.5).flag, .criticalHigh)
    }
}
