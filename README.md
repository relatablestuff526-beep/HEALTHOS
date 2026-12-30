# HEALTHOS

**Comprehensive Native iOS 17+ Personal Health Information, Medical Records & Wearable Analytics Platform**

- **Platform:** Native iOS 17.0+ (Swift 5.10, SwiftUI, Swift Charts)
- **Bundle Identifier:** `com.healthos.app` (Widget Extension: `com.healthos.app.widgets`)
- **Architecture:** Local-first, Privacy-first, Offline-capable, Zero third-party dependencies, Zero mandatory accounts or backend

---

## Core Architecture & Security Guarantees

1. **AES-256-GCM Encrypted Local Vault:** All health records, journals, lab results, medications, and attached clinical PDFs/images are encrypted at rest with `CryptoKit` (`AES.GCM`) using a 256-bit key stored in the iOS Keychain and written with `NSFileProtectionComplete`.
2. **Biometric Protection & Privacy Shield:** Optional `LocalAuthentication` (Face ID / Touch ID / Passcode) lock, configurable auto-lock timer, app-switcher privacy curtain, privacy-masked local notifications by default, and privacy-redacted WidgetKit snapshots by default.
3. **Strict Data Provenance:** Every measurement carries explicit attribution (`HealthKit`, `Imported`, `User Entered`, or `EDUCATIONAL SAMPLE`). HEALTHOS never fabricates personal measurements.
4. **Zero Telemetry:** Zero external network calls, zero tracking SDKs, and PHI-redacted local logging (`HealthLogger`).

---

## Implemented Subsystems (25 / 25)

1. **Health Dashboard** — Customizable modular cards, composite vitality ring (strictly data-driven), quick logging, HealthKit sync, Emergency ICE button.
2. **Cardiac Analytics** — Heart rate, resting HR, HRV (SDNN), VO₂ Max, Tanaka/Karvonen 5-zone training calculator, trend charts.
3. **Respiratory Health** — SpO₂ clinical classification, respiratory rate, PEF, FEV₁, trend charts.
4. **Sleep Intelligence** — Sleep stages (Deep, REM, Core, Awake), sleep efficiency %, sleep debt, circular bedtime consistency score.
5. **Blood Pressure** — AHA/ACC stage classification, Mean Arterial Pressure (MAP), Pulse Pressure, dual-series chart.
6. **Medical Records** — Encrypted clinical document vault, `PDFKit` previewer, `Vision` on-device OCR extraction, full-text search.
7. **Laboratory Management** — Lab panels, automatic reference/critical range flagging, mg/dL ↔ mmol/L clinical unit converter.
8. **Medication Management** — Schedules, 7-day adherence %, supply/refill alerts, dose logging, privacy-masked notifications, EventKit Reminders export.
9. **Fitness Tracking** — Workouts, duration, distance, active calories, average HR, weekly volume, HealthKit workout mapping.
10. **Nutrition & Hydration** — Quick-add hydration ring, Metric/Imperial conversion, calories and macronutrient ledger.
11. **Hearing Health** — Ambient & headphone audio (dBA), WHO/NIOSH 85 dBA / 3 dB exchange daily noise dose & safe exposure limits.
12. **Mobility Analytics** — Walking speed, step length, walking asymmetry %, double support time %, composite gait stability index.
13. **Mental Wellness Journaling** — Mood, energy, stress check-ins, emotion tags, mindful minutes, encrypted private reflections.
14. **Allergies & Immunizations** — Severity-graded allergies (live-linked to Emergency ICE) and vaccination registry with lot/dose/booster tracking.
15. **Appointments & Providers** — Care team directory, preparation checklists, visit notes, native EventKit Calendar export.
16. **Emergency Medical Profile (ICE)** — High-contrast offline ICE card with blood type, contacts, live critical allergies/medications, and printable PDF export.
17. **Health Analytics** — Rolling 7d/30d period comparisons, cross-domain Pearson correlations, z-score baseline anomaly detection.
18. **Unified Health Timeline** — Chronological filterable and searchable feed across all 12 record categories.
19. **Health Goals** — Multi-domain SMART goals evaluated live from store data (including upper-bound targets like Systolic BP).
20. **Import & Export** — Plain & AES-256-GCM passphrase-encrypted `.healthos` backups, CSV vitals/BP with unit normalization & partial-import recovery, HL7 FHIR R4 Bundle import, Clinical Summary PDF export, deterministic duplicate detection.
21. **Research Library** — Curated offline evidence-based clinical reference guides with search and bookmarks.
22. **Dashboard Customization** — Reorderable & toggleable cards, OLED Dark / Clinical Light / System theme, Emerald / Cyan / Violet accents, Metric / Imperial units.
23. **Notifications Center** — Authorization inspector, PHI masking toggle, pending queue viewer, hydration & medication scheduling.
24. **Privacy & Security** — Face ID lock, vault encryption telemetry, non-PHI audit trail, and secure overwrite-before-delete wipe.
25. **Apple Ecosystem Integration** — `HealthKit`, `EventKit` (Calendar & Reminders), `WidgetKit` extension, `AppIntents` / Siri Shortcuts, `PDFKit`, `Vision`, `LocalAuthentication`, `UserNotifications`.

---

## Building Locally (macOS + Xcode 16+)

```bash
brew install xcodegen
xcodegen generate
open HEALTHOS.xcodeproj
```

## Unsigned IPA Note

Automated releases on GitHub Actions produce a verified **unsigned** `.ipa` (`HEALTHOS-v1.0.0.ipa`) because no Apple Developer distribution certificate is stored in CI. An unsigned `.ipa` is **not** directly installable on a stock iOS device without compatible code signing (e.g., Xcode, AltStore, Sideloadly, or enterprise/developer re-signing).

## Documentation

- [Environment Capability Report](docs/ENVIRONMENT_CAPABILITY_REPORT.md)
- [System Architecture](docs/ARCHITECTURE.md)
- [Implementation Registry](docs/IMPLEMENTATION_REGISTRY.md)
- [Security & Privacy Architecture](docs/SECURITY_PRIVACY.md)
- [Repair Log](docs/REPAIR_LOG.md)
