import CryptoKit
import Foundation

// MARK: - Phone number (FR-010)

/// Mongolian mobile numbers: 8 digits, entered without the +976 country code.
enum PhoneNumber {
    static let length = 8

    /// Keeps digits only, drops a pasted "+976"/"976" prefix, and truncates to 8 digits.
    static func sanitize(_ input: String) -> String {
        var digits = input.filter { $0.isASCII && $0.isNumber }
        if digits.count > length, digits.hasPrefix(PhoneMasking.countryCode) { digits.removeFirst(3) }
        return String(digits.prefix(length))
    }

    /// "9911 2233" — grouped for readability while typing.
    static func formatted(_ digits: String) -> String {
        digits.count > 4 ? "\(digits.prefix(4)) \(digits.dropFirst(4))" : digits
    }

    /// Whether `digits` (already sanitized, no country code) is a supported Mongolian mobile number.
    /// The app checks this to give instant feedback; the backend is still the authority (FR-010).
    static func isSupportedMobile(_ digits: String) -> Bool {
        // TODO(user): decide which operator prefixes count as a supported mobile number.
        // Today: any 8-digit number starting with 6–9 (Unitel, Mobicom, Skytel, G-Mobile ranges).
        guard digits.count == length, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        return ["6", "7", "8", "9"].contains(String(digits.prefix(1)))
    }
}

// MARK: - Passcode (app lock, FR-019, FR-178)

/// A 4-digit app passcode. It unlocks this device's stored session; it is not the account password,
/// so forgetting it only means verifying the phone by OTP again.
enum Passcode {
    static let length = 4
    /// Wrong attempts before the local session is wiped and OTP is required again.
    static let maxAttempts = 5

    static func sanitize(_ input: String) -> String {
        String(input.filter { $0.isASCII && $0.isNumber }.prefix(length))
    }

    /// Rejects passcodes that are trivially guessed: all the same digit, or a straight run.
    static func weaknessReason(_ passcode: String) -> String? {
        let digits = passcode.compactMap(\.wholeNumberValue)
        guard digits.count == length else { return nil }
        if Set(digits).count == 1 { return "Бүх орон ижил байж болохгүй." }
        let steps = zip(digits, digits.dropFirst()).map { $1 - $0 }
        if steps.allSatisfy({ $0 == 1 }) || steps.allSatisfy({ $0 == -1 }) {
            return "Дараалсан тоо (1234, 4321) байж болохгүй."
        }
        return nil
    }
}

/// Salted SHA-256 of the passcode plus the failed-attempt count, stored together in the Keychain.
/// The count lives next to the hash so relaunching the app does not reset it.
struct PasscodeRecord: Codable, Hashable, Sendable {
    let salt: Data
    let hash: Data
    var failedAttempts = 0

    static func make(_ passcode: String) -> PasscodeRecord {
        let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
        return PasscodeRecord(salt: salt, hash: digest(passcode, salt: salt))
    }

    func matches(_ passcode: String) -> Bool { Self.digest(passcode, salt: salt) == hash }

    var attemptsRemaining: Int { max(0, Passcode.maxAttempts - failedAttempts) }

    private static func digest(_ passcode: String, salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(passcode.utf8)))
    }
}
