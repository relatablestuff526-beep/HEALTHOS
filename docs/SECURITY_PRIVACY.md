# HEALTHOS — Security & Privacy Architecture

## Threat Model & Controls

1. **Encryption at Rest (`EncryptedVaultStorage`)**
   - All health store snapshots and stored medical documents are encrypted using **AES-256-GCM** (`CryptoKit.AES.GCM.seal`).
   - Master 256-bit symmetric key is stored in the iOS Keychain (`kSecClassGenericPassword`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) with deterministic ephemeral test-key injection for isolated unit tests.
   - Files written to disk enforce `FileProtectionType.complete` (`NSFileProtectionComplete`).

2. **Authentication & Lock Screen (`SecurityPrivacyManager`)**
   - Uses `LocalAuthentication` (`LAContext`) supporting Face ID, Touch ID, and device passcode fallback.
   - When app lock is enabled, `AppLockOverlayView` gates all protected health screens until authenticated, and blurs/hides UI content whenever `scenePhase` transitions to `.inactive` or `.background`.

3. **Zero PHI Leakage (`HealthLogger` & Notification Masking)**
   - `HealthLogger` sanitizes all messages and redacts sensitive fields (names, DOBs, diagnoses, lab values, dosages, blood pressure readings) so medical data is never emitted into debug logs or error strings.
   - Local medication and appointment notifications default to **Privacy Masked** mode (generic notification text with zero drug names or health data on the lock screen).

4. **Encrypted Portable Backups & Exports**
   - Users can export an encrypted `.healthos` archive protected by a user passphrase derived via `HKDF<SHA256>` + random salt + `AES.GCM` authenticated encryption with SHA-256 payload verification.
   - Plain JSON/CSV/PDF exports require explicit user action and display a security confirmation banner.

5. **Secure Deletion**
   - Complete wipe overwrites vault files and stored document blobs with random/zero bytes before removal, clears widget shared snapshots, resets in-memory caches, and records a non-PHI audit entry.

6. **Zero External Network Transmission**
   - HEALTHOS makes zero outbound HTTP requests and bundles zero third-party analytics, crash-reporting, or advertising SDKs.
