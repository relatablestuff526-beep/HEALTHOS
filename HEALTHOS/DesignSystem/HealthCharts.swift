import Charts
import SwiftUI

// MARK: - Generic Vital Trend Chart

public struct VitalTrendChart: View {
    let samples: [VitalSample]
    let tint: Color
    let unit: String

    public init(samples: [VitalSample], tint: Color, unit: String) {
        self.samples = samples.sorted { $0.timestamp < $1.timestamp }
        self.tint = tint
        self.unit = unit
    }

    public var body: some View {
        if samples.isEmpty {
            Text("No measurements recorded yet for chart visualization.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
        } else {
            Chart(samples) { sample in
                AreaMark(
                    x: .value("Date", sample.timestamp),
                    y: .value("Value", sample.value)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [tint.opacity(0.32), tint.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .interpolationMethod(.catmullRom)

                LineMark(
                    x: .value("Date", sample.timestamp),
                    y: .value("Value", sample.value)
                )
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .interpolationMethod(.catmullRom)

                PointMark(
                    x: .value("Date", sample.timestamp),
                    y: .value("Value", sample.value)
                )
                .foregroundStyle(tint)
                .symbolSize(24)
            }
            .chartYAxisLabel(unit)
            .frame(height: 180)
            .accessibilityLabel("Trend chart showing \(samples.count) measurements in \(unit)")
        }
    }
}

// MARK: - Dual-Series Blood Pressure Chart

public struct BloodPressureTrendChart: View {
    let readings: [BloodPressureReading]
    let emerald: Color
    let cyan: Color

    public init(readings: [BloodPressureReading], emerald: Color, cyan: Color) {
        self.readings = readings.sorted { $0.timestamp < $1.timestamp }
        self.emerald = emerald
        self.cyan = cyan
    }

    public var body: some View {
        if readings.isEmpty {
            Text("Log blood pressure readings to display systolic & diastolic trajectories.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 130, alignment: .center)
        } else {
            Chart {
                RuleMark(y: .value("Normal Systolic", 120))
                    .foregroundStyle(emerald.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                RuleMark(y: .value("Normal Diastolic", 80))
                    .foregroundStyle(cyan.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                ForEach(readings) { reading in
                    LineMark(
                        x: .value("Date", reading.timestamp),
                        y: .value("mmHg", reading.systolic),
                        series: .value("Series", "Systolic")
                    )
                    .foregroundStyle(emerald)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    PointMark(
                        x: .value("Date", reading.timestamp),
                        y: .value("mmHg", reading.systolic)
                    )
                    .foregroundStyle(emerald)

                    LineMark(
                        x: .value("Date", reading.timestamp),
                        y: .value("mmHg", reading.diastolic),
                        series: .value("Series", "Diastolic")
                    )
                    .foregroundStyle(cyan)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                    PointMark(
                        x: .value("Date", reading.timestamp),
                        y: .value("mmHg", reading.diastolic)
                    )
                    .foregroundStyle(cyan)
                }
            }
            .chartYScale(domain: 45...200)
            .chartYAxisLabel("mmHg")
            .frame(height: 200)
            .accessibilityLabel("Blood pressure chart showing \(readings.count) systolic and diastolic readings")
        }
    }
}

// MARK: - Sleep Stages Breakdown Chart

public struct SleepStagesChart: View {
    let sessions: [SleepSession]
    let emerald: Color
    let cyan: Color
    let violet: Color
    let amber: Color

    private struct StagePoint: Identifiable {
        let id = UUID()
        let date: Date
        let stage: String
        let hours: Double
        let color: Color
    }

    public init(sessions: [SleepSession], emerald: Color, cyan: Color, violet: Color, amber: Color) {
        self.sessions = Array(sessions.sorted { $0.wakeTime < $1.wakeTime }.suffix(10))
        self.emerald = emerald
        self.cyan = cyan
        self.violet = violet
        self.amber = amber
    }

    public var body: some View {
        let points: [StagePoint] = sessions.flatMap { s -> [StagePoint] in
            [
                StagePoint(date: s.wakeTime, stage: "Deep", hours: s.minutes(for: .deep) / 60.0, color: violet),
                StagePoint(date: s.wakeTime, stage: "REM", hours: s.minutes(for: .rem) / 60.0, color: cyan),
                StagePoint(date: s.wakeTime, stage: "Core", hours: s.minutes(for: .core) / 60.0, color: emerald),
                StagePoint(date: s.wakeTime, stage: "Awake", hours: s.minutes(for: .awake) / 60.0, color: amber)
            ]
        }

        if sessions.isEmpty {
            Text("No sleep sessions available yet.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 130, alignment: .center)
        } else {
            Chart(points) { pt in
                BarMark(
                    x: .value("Night", pt.date, unit: .day),
                    y: .value("Hours", pt.hours)
                )
                .foregroundStyle(by: .value("Stage", pt.stage))
            }
            .chartForegroundStyleScale([
                "Deep": violet,
                "REM": cyan,
                "Core": emerald,
                "Awake": amber
            ])
            .chartYAxisLabel("Hours")
            .frame(height: 190)
            .accessibilityLabel("Sleep stages chart across \(sessions.count) nights")
        }
    }
}
