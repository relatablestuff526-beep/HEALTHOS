import CryptoKit
import Foundation
import Security

public enum VaultStorageError: Error, LocalizedError, Equatable {
    case encryptionFailed
    case decryptionFailed
    case keyUnavailable
    case invalidPassphrase
    case fileNotFound
    case corruptedContainer

    public var errorDescription: String? {
        switch self {
        case .encryptionFailed: return "Failed to encrypt local health data."
        case .decryptionFailed: return "Failed to decrypt local health data. Check credentials or key integrity."
        case .keyUnavailable: return "Secure encryption key is unavailable."
        case .invalidPassphrase: return "Passphrase does not meet minimum security requirements (8+ characters)."
        case .fileNotFound: return "Requested encrypted file could not be found."
        case .corruptedContainer: return "Encrypted data container is corrupted or tampered with."
        }
    }
}

public protocol VaultKeyProviding: Sendable {
    func loadOrCreateMasterKey() throws -> SymmetricKey
    func resetMasterKey() throws
}

/// Production Keychain-backed 256-bit key provider with safe fallback if Keychain is unavailable in unsigned test hosts.
public final class KeychainVaultKeyProvider: VaultKeyProviding, @unchecked Sendable {
    private let service: String
    private let account: String
    private let fallbackDirectory: URL
    private let lock = NSLock()

    public init(
        service: String = "com.healthos.app.vault",
        account: String = "master-aes256-key",
        fallbackDirectory: URL? = nil
    ) {
        self.service = service
        self.account = account
        self.fallbackDirectory = fallbackDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("HEALTHOS", isDirectory: true)
    }

    public func loadOrCreateMasterKey() throws -> SymmetricKey {
        lock.lock()
        defer { lock.unlock() }

        if let keyData = readFromKeychain() {
            return SymmetricKey(data: keyData)
        }

        let newKey = SymmetricKey(size: .bits256)
        let rawData = newKey.withUnsafeBytes { Data($0) }
        if saveToKeychain(rawData) {
            return newKey
        }

        // Fallback for unsigned simulator environments where Keychain entitlement may return errSecMissingEntitlement (-34018)
        let fallbackURL = fallbackDirectory.appendingPathComponent(".vault_key_sim")
        if let existing = try? Data(contentsOf: fallbackURL), existing.count == 32 {
            return SymmetricKey(data: existing)
        }
        try FileManager.default.createDirectory(at: fallbackDirectory, withIntermediateDirectories: true)
        try rawData.write(to: fallbackURL, options: [.atomic, .completeFileProtection])
        return newKey
    }

    public func resetMasterKey() throws {
        lock.lock()
        defer { lock.unlock() }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        let fallbackURL = fallbackDirectory.appendingPathComponent(".vault_key_sim")
        if FileManager.default.fileExists(atPath: fallbackURL.path) {
            try? FileManager.default.removeItem(at: fallbackURL)
        }
    }

    private func readFromKeychain() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            return nil
        }
        return data
    }

    private func saveToKeychain(_ data: Data) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }
}

/// Deterministic in-memory key provider for unit/security/integration tests.
public final class EphemeralVaultKeyProvider: VaultKeyProviding, @unchecked Sendable {
    private var key: SymmetricKey
    private let lock = NSLock()

    public init(key: SymmetricKey = SymmetricKey(size: .bits256)) {
        self.key = key
    }

    public func loadOrCreateMasterKey() throws -> SymmetricKey {
        lock.lock()
        defer { lock.unlock() }
        return key
    }

    public func resetMasterKey() throws {
        lock.lock()
        defer { lock.unlock() }
        key = SymmetricKey(size: .bits256)
    }
}

/// AES-256-GCM encrypted file and document vault with complete file protection and secure deletion.
public final class EncryptedVaultStorage: @unchecked Sendable {
    public let baseDirectory: URL
    public let documentsDirectory: URL
    public let vaultFileURL: URL
    private let keyProvider: VaultKeyProviding
    private let fileManager: FileManager

    public init(
        baseDirectory: URL? = nil,
        keyProvider: VaultKeyProviding = KeychainVaultKeyProvider(),
        fileManager: FileManager = .default
    ) {
        let root = baseDirectory ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("HEALTHOSVault", isDirectory: true)
        self.baseDirectory = root
        self.documentsDirectory = root.appendingPathComponent("Documents", isDirectory: true)
        self.vaultFileURL = root.appendingPathComponent("healthos.vault.enc")
        self.keyProvider = keyProvider
        self.fileManager = fileManager
    }

    public func ensureDirectories() throws {
        try fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: documentsDirectory, withIntermediateDirectories: true)
    }

    // MARK: - AES-256-GCM Primitives

    public func encrypt(_ plaintext: Data) throws -> Data {
        let key = try keyProvider.loadOrCreateMasterKey()
        guard let sealed = try? AES.GCM.seal(plaintext, using: key),
              let combined = sealed.combined else {
            throw VaultStorageError.encryptionFailed
        }
        return combined
    }

    public func decrypt(_ ciphertext: Data) throws -> Data {
        let key = try keyProvider.loadOrCreateMasterKey()
        guard let box = try? AES.GCM.SealedBox(combined: ciphertext),
              let plaintext = try? AES.GCM.open(box, using: key) else {
            throw VaultStorageError.decryptionFailed
        }
        return plaintext
    }

    // MARK: - Passphrase-Protected Portable Backup Container

    public struct EncryptedPortableContainer: Codable, Sendable {
        public var format: String
        public var saltBase64: String
        public var ciphertextBase64: String
        public var payloadSHA256: String
        public var createdAt: Date
    }

    public func encryptForExport(_ plaintext: Data, passphrase: String) throws -> Data {
        guard passphrase.count >= 8 else {
            throw VaultStorageError.invalidPassphrase
        }
        var saltBytes = [UInt8](repeating: 0, count: 32)
        for i in 0..<saltBytes.count {
            saltBytes[i] = UInt8.random(in: 0...255)
        }
        let salt = Data(saltBytes)
        let derivedKey = deriveKey(passphrase: passphrase, salt: salt)
        guard let sealed = try? AES.GCM.seal(plaintext, using: derivedKey),
              let combined = sealed.combined else {
            throw VaultStorageError.encryptionFailed
        }
        let digest = SHA256.hash(data: plaintext).map { String(format: "%02x", $0) }.joined()
        let container = EncryptedPortableContainer(
            format: "HEALTHOS-AES256GCM-HKDF-V1",
            saltBase64: salt.base64EncodedString(),
            ciphertextBase64: combined.base64EncodedString(),
            payloadSHA256: digest,
            createdAt: Date()
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(container)
    }

    public func decryptFromExport(_ containerData: Data, passphrase: String) throws -> Data {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let container = try? decoder.decode(EncryptedPortableContainer.self, from: containerData),
              container.format == "HEALTHOS-AES256GCM-HKDF-V1",
              let salt = Data(base64Encoded: container.saltBase64),
              let combined = Data(base64Encoded: container.ciphertextBase64) else {
            throw VaultStorageError.corruptedContainer
        }
        let derivedKey = deriveKey(passphrase: passphrase, salt: salt)
        guard let box = try? AES.GCM.SealedBox(combined: combined),
              let plaintext = try? AES.GCM.open(box, using: derivedKey) else {
            throw VaultStorageError.decryptionFailed
        }
        let computedHash = SHA256.hash(data: plaintext).map { String(format: "%02x", $0) }.joined()
        guard computedHash == container.payloadSHA256 else {
            throw VaultStorageError.corruptedContainer
        }
        return plaintext
    }

    private func deriveKey(passphrase: String, salt: Data) -> SymmetricKey {
        let inputKey = SymmetricKey(data: Data(passphrase.utf8))
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: inputKey,
            salt: salt,
            info: Data("HEALTHOS.PortableBackup.v1".utf8),
            outputByteCount: 32
        )
    }

    // MARK: - Snapshot Persistence

    public func saveSnapshot(_ snapshot: HealthVaultSnapshot) throws {
        try ensureDirectories()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let plaintext = try encoder.encode(snapshot)
        let encrypted = try encrypt(plaintext)
        try encrypted.write(to: vaultFileURL, options: [.atomic, .completeFileProtection])
    }

    public func loadSnapshot() throws -> HealthVaultSnapshot? {
        guard fileManager.fileExists(atPath: vaultFileURL.path) else {
            return nil
        }
        let encrypted = try Data(contentsOf: vaultFileURL)
        let plaintext = try decrypt(encrypted)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(HealthVaultSnapshot.self, from: plaintext)
    }

    // MARK: - Encrypted Document Attachments

    public func saveDocument(data: Data, fileName: String) throws -> String {
        try ensureDirectories()
        let sanitizedName = sanitizeFileName(fileName)
        let uniqueName = "\(UUID().uuidString.prefix(8))_\(sanitizedName).enc"
        let destURL = documentsDirectory.appendingPathComponent(uniqueName)
        let encrypted = try encrypt(data)
        try encrypted.write(to: destURL, options: [.atomic, .completeFileProtection])
        return uniqueName
    }

    public func loadDocument(storedFileName: String) throws -> Data {
        let safeName = URL(fileURLWithPath: storedFileName).lastPathComponent
        let fileURL = documentsDirectory.appendingPathComponent(safeName)
        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw VaultStorageError.fileNotFound
        }
        let encrypted = try Data(contentsOf: fileURL)
        return try decrypt(encrypted)
    }

    public func deleteDocument(storedFileName: String) throws {
        let safeName = URL(fileURLWithPath: storedFileName).lastPathComponent
        let fileURL = documentsDirectory.appendingPathComponent(safeName)
        try secureDeleteFile(at: fileURL)
    }

    public func storedDocumentCount() -> Int {
        (try? fileManager.contentsOfDirectory(atPath: documentsDirectory.path).count) ?? 0
    }

    public func vaultSizeBytes() -> Int64 {
        var total: Int64 = 0
        if let attrs = try? fileManager.attributesOfItem(atPath: vaultFileURL.path),
           let size = attrs[.size] as? Int64 {
            total += size
        }
        if let files = try? fileManager.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: [.fileSizeKey]) {
            for url in files {
                if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }

    // MARK: - Secure Overwrite & Wipe

    public func secureDeleteFile(at url: URL) throws {
        guard fileManager.fileExists(atPath: url.path) else { return }
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let fileSize = attrs[.size] as? Int, fileSize > 0 {
            let zeros = Data(repeating: 0, count: min(fileSize, 10_000_000))
            if let handle = try? FileHandle(forWritingTo: url) {
                try? handle.seek(toOffset: 0)
                try? handle.write(contentsOf: zeros)
                try? handle.synchronize()
                try? handle.close()
            }
        }
        try fileManager.removeItem(at: url)
    }

    public func secureWipeAll() throws {
        if fileManager.fileExists(atPath: vaultFileURL.path) {
            try secureDeleteFile(at: vaultFileURL)
        }
        if let files = try? fileManager.contentsOfDirectory(at: documentsDirectory, includingPropertiesForKeys: nil) {
            for fileURL in files {
                try? secureDeleteFile(at: fileURL)
            }
        }
        try keyProvider.resetMasterKey()
    }

    private func sanitizeFileName(_ name: String) -> String {
        let base = URL(fileURLWithPath: name).lastPathComponent
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let cleaned = base.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned)
        return str.isEmpty ? "document.bin" : str
    }
}
