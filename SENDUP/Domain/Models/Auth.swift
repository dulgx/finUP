import Foundation

// Registration, sign-in and session (FR §7.2, AC-01, NFR-002).

/// Why the code was sent. The backend decides: an already-registered number signs in instead of
/// creating a duplicate account (FR-015, AC-01).
enum OTPPurpose: String, Hashable, Sendable, Codable {
    case registration
    case signIn
}

/// A one-time code sent by SMS (FR-011, FR-013, FR-014).
struct OTPChallenge: Hashable, Sendable {
    let id: String
    let purpose: OTPPurpose
    let maskedPhone: String
    let codeLength: Int
    let expiresAt: Date
    /// Server-side resend limit (FR-014). The app only displays it.
    let resendAvailableAt: Date
}

/// A required document the customer must actively accept before continuing (FR-032 … FR-034).
struct RequiredConsent: Identifiable, Hashable, Sendable, Codable {
    let id: String
    let title: String
    let version: String
    let summary: String
}

/// Authenticated session. Tokens live only in the Keychain (NFR-002) and are never logged (NFR-004).
struct AuthSession: Hashable, Sendable, Codable {
    let accessToken: String
    let refreshToken: String
    /// Backend-controlled expiry (FR-016).
    let expiresAt: Date
    let customerFirstName: String?
    let maskedPhone: String
    /// Consents still to accept, e.g. for a new account or a changed version (FR-037).
    var pendingConsents: [RequiredConsent]

    func isExpired(at now: Date) -> Bool { expiresAt <= now }
}

enum OTPVerificationResult: Hashable, Sendable {
    case verified(AuthSession)
    case invalidCode(attemptsRemaining: Int)
    /// FR-013: an expired code never authenticates.
    case codeExpired
    /// Too many wrong codes; the backend blocks this number for a while.
    case locked
}

/// Business rules the sign-in screens react to specifically.
enum AuthFlowError: Error, Hashable, Sendable {
    /// FR-014: resend limit reached on the server.
    case rateLimited(retryAt: Date)
    /// The number is not a supported Mongolian mobile number (server-side check).
    case unsupportedNumber
    /// The refresh token was rejected; the customer must verify by OTP again (FR-018).
    case sessionExpired
}
