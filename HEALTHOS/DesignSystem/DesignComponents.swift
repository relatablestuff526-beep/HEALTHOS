import SwiftUI

// MARK: - Glassmorphic OLED Card Container

public struct HealthCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let accent: AccentPalette
    private let accentEdge: Color?
    private let content: () -> Content

    public init(
        accent: AccentPalette = .emerald,
        accentEdge: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.accent = accent
        self.accentEdge = accentEdge
        self.content = content
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: accent)
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke((accentEdge ?? theme.cardBorder).opacity(accentEdge == nil ? 1.0 : 0.45), lineWidth: 1)
                    )
            )
    }
}

// MARK: - Telemetry Metric Tile

public struct MetricTileView: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let value: String
    let unit: String
    let icon: String
    let tint: Color
    let subtitle: String?

    public init(
        title: String,
        value: String,
        unit: String = "",
        icon: String,
        tint: Color,
        subtitle: String? = nil
    ) {
        self.title = title
        self.value = value
        self.unit = unit
        self.icon = icon
        self.tint = tint
        self.subtitle = subtitle
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.secondaryText)
                }
            }
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(tint)
                    .lineLimit(2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.cardBorder, lineWidth: 1)
                )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value) \(unit) \(subtitle ?? "")")
    }
}

// MARK: - Data Provenance Badge

public struct DataSourceBadge: View {
    let source: DataSourceAttribution

    public init(source: DataSourceAttribution) {
        self.source = source
    }

    private var badgeColor: Color {
        switch source {
        case .healthKit: return .cyan
        case .imported: return .purple
        case .userEntered: return .green
        case .educationalSample: return .orange
        }
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: source.isSample ? "flask.fill" : "checkmark.shield.fill")
                .font(.system(size: 9, weight: .bold))
            Text(source.shortLabel)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .foregroundStyle(badgeColor)
        .background(badgeColor.opacity(0.16), in: Capsule())
        .accessibilityLabel("Data source: \(source.detailDescription)")
    }
}

// MARK: - Educational Sample Banner

public struct EducationalSampleBanner: View {
    let onClear: () -> Void

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "flask.fill")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("EDUCATIONAL SAMPLE DATA ACTIVE")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
                Text("Clearly labeled demo measurements are shown alongside any personal entries.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Clear") {
                onClear()
            }
            .buttonStyle(.bordered)
            .tint(.orange)
            .controlSize(.small)
            .accessibilityIdentifier("clearSampleBannerButton")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orange.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                )
        )
    }
}

// MARK: - Section Header

public struct SectionHeaderView: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let subtitle: String?
    let icon: String?

    public init(_ title: String, subtitle: String? = nil, icon: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.emerald)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(theme.primaryText)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
            Spacer()
        }
    }
}

// MARK: - Empty State Panel

public struct EmptyDomainStateView: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    public init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(theme.emerald)
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.primaryText)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(theme.emerald)
                    .padding(.top, 4)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(theme.cardBorder, lineWidth: 1)
                )
        )
    }
}

// MARK: - Animated Vitality Ring Gauge

public struct VitalityRingGauge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let score: Int?
    let tint: Color
    let secondaryTint: Color

    public init(score: Int?, tint: Color, secondaryTint: Color) {
        self.score = score
        self.tint = tint
        self.secondaryTint = secondaryTint
    }

    public var body: some View {
        let fraction = score.map { min(1.0, max(0.0, Double($0) / 100.0)) } ?? 0
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: 11)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    AngularGradient(colors: [tint, secondaryTint, tint], center: .center),
                    style: StrokeStyle(lineWidth: 11, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.7), value: fraction)
            VStack(spacing: 1) {
                Text(score.map(String.init) ?? "—")
                    .font(.title2.weight(.bold).monospacedDigit())
                Text("INDEX")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 82, height: 82)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { "Vitality index \($0) out of 100" } ?? "No vitality index available yet")
    }
}

// MARK: - Hub Navigation Tile

public struct HubFeatureRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let title: String
    let subtitle: String
    let badge: String?
    let tint: Color

    public init(icon: String, title: String, subtitle: String, badge: String? = nil, tint: Color) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.tint = tint
    }

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(0.16))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.primaryText)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            if let badge, !badge.isEmpty {
                Text(badge)
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(tint)
                    .background(tint.opacity(0.15), in: Capsule())
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.secondaryText.opacity(0.7))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.cardBorder, lineWidth: 1)
                )
        )
    }
}
