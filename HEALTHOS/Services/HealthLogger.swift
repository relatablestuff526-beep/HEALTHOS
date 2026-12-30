import Foundation
import os

/// PHI-safe application logger. Redacts personal identifiers, medical values,
/// and sensitive tokens so protected health information is never exposed in logs or crash messages.
public final class HealthLogger: @unchecked Sendable {
    public static let shared = HealthLogger()

    private let osLog = Logger(subsystem: "com.healthos.app", category: "healthos")
    private let lock = NSLock()
    private var recentSanitizedEntries: [String] = []
    private let maxEntries = 200

    public init() {}

    public func info(_ message: String, category: String = "general") {
        let safe = Self.sanitize(message)
        record(level: "INFO", category: category, message: safe)
        osLog.info("[\(category, privacy: .public)] \(safe, privacy: .public)")
    }

    public func warning(_ message: String, category: String = "general") {
        let safe = Self.sanitize(message)
        record(level: "WARN", category: category, message: safe)
        osLog.warning("[\(category, privacy: .public)] \(safe, privacy: .public)")
    }

    public func error(_ message: String, category: String = "general") {
        let safe = Self.sanitize(message)
        record(level: "ERROR", category: category, message: safe)
        osLog.error("[\(category, privacy: .public)] \(safe, privacy: .public)")
    }

    public func sanitizedErrorDescription(_ error: Error) -> String {
        Self.sanitize(error.localizedDescription)
    }

    public var capturedEntries: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recentSanitizedEntries
    }

    public func clearCapturedEntries() {
        lock.lock()
        defer { lock.unlock() }
        recentSanitizedEntries.removeAll()
    }

    private func record(level: String, category: String, message: String) {
        lock.lock()
        defer { lock.unlock() }
        recentSanitizedEntries.append("[\(level)][\(category)] \(message)")
        if recentSanitizedEntries.count > maxEntries {
            recentSanitizedEntries.removeFirst(recentSanitizedEntries.count - maxEntries)
        }
    }

    /// Strips potential PHI patterns (emails, phone numbers, SSNs, BP readings, dosages, key=value PHI markers).
    public static func sanitize(_ raw: String) -> String {
        var result = raw
        let patterns: [(String, String)] = [
            // Email addresses
            (#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, "[REDACTED_EMAIL]"),
            // SSN-like patterns
            (#"\b\d{3}-\d{2}-\d{4}\b"#, "[REDACTED_ID]"),
            // Phone numbers
            (#"\b(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]\d{3}[-.\s]\d{4}\b"#, "[REDACTED_PHONE]"),
            // Blood pressure values like 120/80
            (#"\b\d{2,3}/\d{2,3}\s*(?:mmHg)?\b"#, "[REDACTED_BP]"),
            // Medication dosage patterns like 10mg, 500 mg, 20mcg
            (#"\b\d+(?:\.\d+)?\s*(?:mg|mcg|mL|IU|units)\b"#, "[REDACTED_DOSE]"),
            // Explicit sensitive fields (name=, dob=, patient=, diagnosis=)
            (#"(?i)\b(?:patient|name|dob|diagnosis|medication|allergy)\s*[:=]\s*[^,;\n]+"#, "[REDACTED_PHI]")
        ]
        for (pattern, replacement) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
                let range = NSRange(result.startIndex..., in: result)
                result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: replacement)
            }
        }
        return result
    }
}
