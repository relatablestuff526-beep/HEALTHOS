import SwiftUI

/// Premium OLED-friendly Dark & Clinical Light theme engine for HEALTHOS.
public struct HealthOSTheme: Sendable {
    public let colorScheme: ColorScheme
    public let accent: AccentPalette

    public init(colorScheme: ColorScheme, accent: AccentPalette = .emerald) {
        self.colorScheme = colorScheme
        self.accent = accent
    }

    public var isDark: Bool { colorScheme == .dark }

    // MARK: - Surfaces

    public var canvasBackground: Color {
        isDark ? Color(red: 0.020, green: 0.027, blue: 0.043) : Color(red: 0.953, green: 0.965, blue: 0.976)
    }

    public var cardBackground: Color {
        isDark ? Color(red: 0.055, green: 0.075, blue: 0.110) : Color.white
    }

    public var elevatedSurface: Color {
        isDark ? Color(red: 0.086, green: 0.114, blue: 0.165) : Color(red: 0.925, green: 0.945, blue: 0.965)
    }

    public var cardBorder: Color {
        isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.08)
    }

    // MARK: - Typography Colors

    public var primaryText: Color {
        isDark ? Color(red: 0.95, green: 0.97, blue: 0.99) : Color(red: 0.07, green: 0.10, blue: 0.15)
    }

    public var secondaryText: Color {
        isDark ? Color(red: 0.62, green: 0.69, blue: 0.78) : Color(red: 0.36, green: 0.43, blue: 0.52)
    }

    // MARK: - Accents

    public var emerald: Color {
        isDark ? Color(red: 0.063, green: 0.725, blue: 0.506) : Color(red: 0.020, green: 0.588, blue: 0.412)
    }

    public var cyan: Color {
        isDark ? Color(red: 0.024, green: 0.714, blue: 0.831) : Color(red: 0.031, green: 0.569, blue: 0.698)
    }

    public var violet: Color {
        isDark ? Color(red: 0.545, green: 0.361, blue: 0.965) : Color(red: 0.486, green: 0.227, blue: 0.929)
    }

    public var primaryAccent: Color {
        switch accent {
        case .emerald: return emerald
        case .cyan: return cyan
        case .violet: return violet
        }
    }

    public var warningAmber: Color {
        isDark ? Color(red: 0.961, green: 0.620, blue: 0.043) : Color(red: 0.851, green: 0.467, blue: 0.024)
    }

    public var criticalRed: Color {
        isDark ? Color(red: 0.937, green: 0.267, blue: 0.267) : Color(red: 0.863, green: 0.149, blue: 0.149)
    }

    public var heroGradient: LinearGradient {
        LinearGradient(
            colors: [primaryAccent.opacity(isDark ? 0.22 : 0.14), cyan.opacity(isDark ? 0.12 : 0.08), violet.opacity(isDark ? 0.10 : 0.06)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public func color(for category: BloodPressureCategory) -> Color {
        switch category {
        case .normal: return emerald
        case .elevated: return cyan
        case .stage1Hypertension: return warningAmber
        case .stage2Hypertension, .hypertensiveCrisis: return criticalRed
        }
    }

    public func color(for flag: LabFlag) -> Color {
        switch flag {
        case .normal: return emerald
        case .low, .high: return warningAmber
        case .criticalLow, .criticalHigh: return criticalRed
        case .unknown: return secondaryText
        }
    }

    public func color(for severity: AllergySeverity) -> Color {
        switch severity {
        case .mild: return cyan
        case .moderate: return warningAmber
        case .severe, .anaphylaxis: return criticalRed
        }
    }
}

public extension AppAppearance {
    var preferredSwiftUIColorScheme: ColorScheme? {
        switch self {
        case .oledDark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}
