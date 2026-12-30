# HEALTHOS — Environment & Capability Audit Report

**Audit Date:** 2026-12-30 UTC  
**Local Execution Host:** Linux `x86_64` — Ubuntu 24.04.5 LTS (`devbox`)  
**Remote Build & Test Infrastructure:** GitHub Actions macOS Runner (`macos-15-intel`)

## 1. Local Environment Audit (Verified)

| Capability | Status | Verified Output / Notes |
|---|---|---|
| Operating System | Verified | Ubuntu 24.04.5 LTS (`Linux 6.18.65 x86_64`) |
| Xcode / `xcodebuild` | Unavailable Locally | Not installed on Linux host; executed via GitHub Actions `macos-15-intel` |
| iOS SDK / Simulator (`xcrun`) | Unavailable Locally | Executed via GitHub Actions `macos-15-intel` with Xcode iOS SDK & `simctl` |
| Swift / SwiftPM (`swift`, `swiftc`) | Unavailable Locally | Executed via GitHub Actions `macos-15-intel` |
| XcodeGen (`xcodegen`) | Unavailable Locally | Installed on macOS runner via official release artifact bundle (`v2.49.1`) |
| Git | Available | `/usr/bin/git` (`git version 2.56.1`) |
| GitHub CLI (`gh`) | Available | `/opt/antigravity/bin/gh` (`gh version 2.103.3`) |
| GitHub Authentication | Verified | Authenticated as `relatablestuff526-beep` via HTTPS |
| Python 3 + Pillow | Available | Python `3.12.16`, Pillow `13.0.0` (used for AppIcon asset generation & validation scripts) |
| Archive / Checksum Tools | Available | `zip`, `unzip`, `sha256sum`, `shasum`, `jq`, `curl` |

## 2. Remote macOS Build & Test Runner Audit

- **Runner:** `macos-15-intel` (verified active and succeeding on GitHub Actions for the authenticated account on 2026-12-30).
- **Capabilities on macOS Runner:**
  - Full Xcode toolchain (`xcodebuild`, `xcrun`, `simctl`, `swift`).
  - iOS SDK compilation (Debug & Release configurations).
  - XcodeGen project generation from `project.yml`.
  - Automated XCTest (Unit, Integration, Security, Performance, Offline, Data Integrity) and XCUITest execution on booted iOS Simulator.
  - Release `.xcarchive` generation and unsigned `.ipa` packaging + structural validation (`unzip -t`, `Info.plist`, binary, assets, embedded widget extension).

## 3. Genuine Limitations Identified Before Implementation

1. **Code Signing / Provisioning Profiles:** No Apple Developer Program certificate or provisioning profile is present in CI. Release packaging therefore produces a verified **unsigned** `.ipa` (`HEALTHOS-v1.0.0.ipa`), which requires compatible signing (e.g., Xcode, AltStore, Sideloadly, or enterprise signing) before installation on a physical iOS device.
2. **Physical Hardware Sensors & Apple Watch:** Live optical HR/ECG sensor streams, live physical Apple Watch pairing, and physical Face ID hardware cannot run on an iOS Simulator. All Apple framework integrations (`HealthKit`, `EventKit`, `LocalAuthentication`, `UserNotifications`, `Vision`, `PDFKit`, `WidgetKit`, `AppIntents`) are implemented against official public iOS APIs AND abstracted behind testable protocols so permission flows, edge cases, error paths, and full end-to-end integration logic are verified deterministically in automated tests.
3. **Apple Public API Boundaries:**
   - iOS provides no public API to read/write the system Apple Health Medical ID; HEALTHOS maintains its own local encrypted Emergency Medical Profile.
   - Real-time raw optical PPG/ECG streaming from Apple Watch is not exposed by public HealthKit APIs (only finalized HealthKit samples/workouts).
   - Apple's restricted `HKClinicalRecord` SMART-on-FHIR portal entitlement requires institutional Apple approval; HEALTHOS supports open local HL7 FHIR R4 JSON bundle import/export directly on device.
