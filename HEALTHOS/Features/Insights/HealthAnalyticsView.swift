import SwiftUI

public struct HealthAnalyticsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var windowDays: Int = 7

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let trackedKinds: [VitalMetricKind] = [.restingHeartRate, .hrvSDNN, .oxygenSaturation, .respiratoryRate, .walkingSpeed, .steps]
        let comparisons = trackedKinds.compactMap {
            HealthAnalyticsEngine.comparePeriods(samples: store.snapshot.vitals, kind: $0, windowDays: windowDays)
        }
        let correlations = HealthAnalyticsEngine.computeCrossDomainCorrelations(snapshot: store.snapshot)
        let anomalies = HealthAnalyticsEngine.detectAnomalies(in: store.snapshot.vitals, zThreshold: 1.9)

        ScrollView {
            LazyVStack(spacing: 16) {
                Picker("Comparison Window", selection: $windowDays) {
                    Text("7-Day Window").tag(7)
                    Text("30-Day Window").tag(30)
                }
                .pickerStyle(.segmented)

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Period-Over-Period Comparisons", subtitle: "Current \(windowDays)d vs previous \(windowDays)d", icon: "arrow.left.arrow.right")
                        if comparisons.isEmpty {
                            Text("Collect measurements across two consecutive \(windowDays)-day windows to compare deltas.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(comparisons, id: \.metricName) { cmp in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(cmp.metricName).font(.subheadline.weight(.semibold))
                                        Text("Prev \(String(format: "%.1f", cmp.previousAverage)) → Now \(String(format: "%.1f", cmp.currentAverage)) \(cmp.unit)")
                                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    let sign = cmp.percentDelta >= 0 ? "+" : ""
                                    Text("\(sign)\(String(format: "%.1f", cmp.percentDelta))%")
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                        .foregroundStyle(cmp.percentDelta >= 0 ? theme.emerald : theme.cyan)
                                }
                                Divider().opacity(0.2)
                            }
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Cross-Domain Correlations", subtitle: "Statistical Pearson r (non-diagnostic)", icon: "point.3.connected.trianglepath.dotted")
                        if correlations.isEmpty {
                            Text("Record at least 3 paired days across Sleep, HRV, Hydration, or Mood to compute correlations.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(correlations) { c in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(c.title).font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text("r = \(String(format: "%.2f", c.coefficient))")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(theme.violet)
                                    }
                                    Text(c.interpretation).font(.caption).foregroundStyle(theme.secondaryText)
                                }
                                Divider().opacity(0.2)
                            }
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeaderView("Baseline Deviations (Z-Score)", subtitle: "Statistical outliers ≥1.9σ from personal mean", icon: "exclamationmark.bubble.fill")
                        if anomalies.isEmpty {
                            Text("No statistical outliers detected in your recorded measurements.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(anomalies.prefix(8)) { finding in
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(finding.metricKind.displayName).font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text(String(format: "%+.1fσ", finding.zScore))
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(theme.warningAmber)
                                    }
                                    Text(finding.description).font(.caption).foregroundStyle(theme.secondaryText)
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
        .navigationTitle("Health Analytics")
    }
}
