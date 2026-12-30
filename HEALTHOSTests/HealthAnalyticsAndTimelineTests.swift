import XCTest
@testable import HEALTHOS

final class HealthAnalyticsAndTimelineTests: XCTestCase {

    func testVitalityScoreNeverFabricatesOnEmptyVault() {
        let empty = HealthVaultSnapshot()
        XCTAssertNil(HealthAnalyticsEngine.computeVitalityScore(snapshot: empty))
    }

    func testRollingAverageAndPeriodComparison() {
        let now = Date()
        let cal = Calendar.current
        var samples: [VitalSample] = []
        // Current 7 days: avg 60
        for d in 0..<7 {
            let t = cal.date(byAdding: .day, value: -d, to: now)!
            samples.append(VitalSample(kind: .restingHeartRate, value: 60, timestamp: t))
        }
        // Previous 7 days: avg 66
        for d in 8..<14 {
            let t = cal.date(byAdding: .day, value: -d, to: now)!
            samples.append(VitalSample(kind: .restingHeartRate, value: 66, timestamp: t))
        }

        let avg = HealthAnalyticsEngine.rollingAverage(samples: samples, kind: .restingHeartRate, days: 7, referenceDate: now)
        XCTAssertEqual(avg ?? 0, 60.0, accuracy: 0.01)

        let cmp = HealthAnalyticsEngine.comparePeriods(samples: samples, kind: .restingHeartRate, windowDays: 7, referenceDate: now)
        XCTAssertNotNil(cmp)
        XCTAssertEqual(cmp?.absoluteDelta ?? 0, -6.0, accuracy: 0.01)
        XCTAssertLessThan(cmp?.percentDelta ?? 0, -8.5)
    }

    func testPearsonCorrelationAndCrossDomainInsights() {
        let rPos = HealthAnalyticsEngine.pearsonCorrelation(xs: [1, 2, 3, 4, 5], ys: [2, 4, 6, 8, 10])
        XCTAssertEqual(rPos ?? 0, 1.0, accuracy: 0.0001)

        let rNeg = HealthAnalyticsEngine.pearsonCorrelation(xs: [1, 2, 3, 4, 5], ys: [10, 8, 6, 4, 2])
        XCTAssertEqual(rNeg ?? 0, -1.0, accuracy: 0.0001)

        XCTAssertNil(HealthAnalyticsEngine.pearsonCorrelation(xs: [1, 2], ys: [1, 2]))

        let sampleSnap = SampleDataProvider.generateEducationalDataset()
        let insights = HealthAnalyticsEngine.computeCrossDomainCorrelations(snapshot: sampleSnap)
        XCTAssertFalse(insights.isEmpty)
        XCTAssertNotNil(HealthAnalyticsEngine.computeVitalityScore(snapshot: sampleSnap))
    }

    func testZScoreAnomalyDetection() {
        let now = Date()
        var samples: [VitalSample] = (0..<10).map { i in
            VitalSample(kind: .restingHeartRate, value: 60.0 + Double(i % 2), timestamp: now.addingTimeInterval(Double(-i * 3600)))
        }
        samples.append(VitalSample(kind: .restingHeartRate, value: 98.0, timestamp: now))

        let anomalies = HealthAnalyticsEngine.detectAnomalies(in: samples, zThreshold: 2.0)
        XCTAssertEqual(anomalies.count, 1)
        XCTAssertEqual(anomalies.first?.value, 98.0)
    }

    func testUnifiedTimelineSearchAndCategoryFiltering() {
        let snap = SampleDataProvider.generateEducationalDataset()
        let all = HealthAnalyticsEngine.buildTimeline(snapshot: snap)
        XCTAssertGreaterThan(all.count, 50)
        // Verify descending chronological order
        for i in 0..<(all.count - 1) {
            XCTAssertGreaterThanOrEqual(all[i].timestamp, all[i + 1].timestamp)
        }

        let bpOnly = HealthAnalyticsEngine.buildTimeline(snapshot: snap, categoryFilter: .bloodPressure)
        XCTAssertFalse(bpOnly.isEmpty)
        XCTAssertTrue(bpOnly.allSatisfy { $0.category == .bloodPressure })

        let lipidSearch = HealthAnalyticsEngine.buildTimeline(snapshot: snap, searchQuery: "lipid")
        XCTAssertFalse(lipidSearch.isEmpty)
        XCTAssertTrue(lipidSearch.contains { $0.category == .lab })
    }

    func testGoalEvaluationLowerAndUpperBound() {
        var snap = HealthVaultSnapshot()
        snap.goals = [
            HealthGoal(title: "Hydration", domain: .hydrationML, targetValue: 2000),
            HealthGoal(title: "Systolic Ceiling", domain: .systolicBP, targetValue: 120)
        ]
        snap.hydrationEntries = [HydrationEntry(timestamp: Date(), milliliters: 1000)]
        snap.bloodPressureReadings = [BloodPressureReading(systolic: 116, diastolic: 74, timestamp: Date())]

        let evals = HealthAnalyticsEngine.evaluateGoals(snapshot: snap)
        XCTAssertEqual(evals.count, 2)
        let hyd = evals.first { $0.goal.domain == .hydrationML }
        XCTAssertEqual(hyd?.progressFraction ?? 0, 0.5, accuracy: 0.01)
        XCTAssertEqual(hyd?.isAchieved, false)

        let bp = evals.first { $0.goal.domain == .systolicBP }
        XCTAssertEqual(bp?.isAchieved, true)
        XCTAssertEqual(bp?.progressFraction ?? 0, 1.0, accuracy: 0.01)
    }
}
