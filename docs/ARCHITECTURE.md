# HEALTHOS — System Architecture Specification

## 1. Platform & Technical Stack
- **Application Name:** HEALTHOS
- **Bundle Identifier:** `com.healthos.app`
- **Widget Extension Identifier:** `com.healthos.app.widgets`
- **Platform:** Native iOS 17.0+
- **Language & UI:** Swift 5.10, SwiftUI, Swift Charts
- **Apple Frameworks:** `HealthKit`, `EventKit`, `WidgetKit`, `UserNotifications`, `LocalAuthentication`, `CryptoKit`, `Security`, `PDFKit`, `Vision`, `AppIntents`, `UniformTypeIdentifiers`
- **Third-Party Dependencies:** None (0 external packages — minimal supply-chain risk, 100% offline deterministic builds)

## 2. Core Architectural Principles
1. **Local-First & Offline-Capable:** Every core workflow operates with zero network connectivity.
2. **Privacy-First & Zero Telemetry:** No account creation, no mandatory backend, no analytics SDKs, no outbound transmission of PHI.
3. **Explicit Data Provenance:** Every stored health record carries a `DataSourceAttribution` tag (`healthKit`, `imported`, `userEntered`, or `educationalSample`). Personal measurements are never fabricated.
4. **Encrypted At-Rest Storage:** All structured health data and imported medical documents are encrypted with AES-256-GCM (`CryptoKit`) using a device-scoped key stored in the iOS Keychain (with `.completeFileProtection` on disk).
5. **Protocol-Oriented Service Layer:** Every Apple platform integration (`HealthKitManaging`, `BiometricAuthenticating`, `CalendarReminderSyncing`, `NotificationScheduling`, `DocumentOCRProcessing`) is protocol-backed for full unit, integration, security, and offline testing.

## 3. Module Architecture

```
HEALTHOS
├── App/               # Lifecycle, Dependency Container, Root 5-Tab Navigation, Onboarding, App Lock Curtain
├── DesignSystem/      # OLED Dark & Light Theme, Emerald/Cyan/Violet palette, Reusable Cards, Interactive Charts
├── Models/            # Codable, Identifiable, Hashable domain models across all 25 subsystems + Provenance & Audit
├── Services/          # Encrypted Vault, HealthDataStore, Calculations, Analytics Engine, HealthKit, EventKit,
│                      # Notifications, OCR/PDF, JSON/CSV/FHIR/PDF Import-Export, Security, Sample Data, App Intents
├── Features/
│   ├── Dashboard/     # Customizable Health Dashboard & Layout Editor
│   ├── Vitals/        # Cardiac, Respiratory, Sleep, Blood Pressure, Hearing, Mobility
│   ├── Clinical/      # Medical Records, Labs, Medications, Allergies & Immunizations, Appointments, Emergency ICE
│   ├── Wellness/      # Fitness, Nutrition & Hydration, Mental Wellness Journal, Health Goals
│   └── Insights/      # Cross-Domain Analytics, Unified Timeline, Import/Export, Research Library, Notifications, Privacy
└── HEALTHOSWidgetExtension/
                       # WidgetKit Home Screen & Lock Screen widgets reading sanitized App Group snapshot
```

## 4. Navigation Topology
- **Tab 1 — Dashboard:** Vitality overview, customizable cards, quick log actions, HealthKit sync, Emergency ICE shortcut, educational sample controls.
- **Tab 2 — Vitals:** Cardiac, Respiratory, Sleep, Blood Pressure, Hearing, Mobility.
- **Tab 3 — Clinical:** Medical Records (PDF + OCR), Labs, Medications, Allergies & Immunizations, Appointments & Providers, Emergency Profile.
- **Tab 4 — Wellness:** Fitness Workouts, Nutrition & Hydration, Mental Wellness Journal, Health Goals.
- **Tab 5 — Insights:** Health Analytics, Unified Health Timeline, Import & Export, Research Library, Notifications Center, Privacy & Security, Ecosystem Status.
