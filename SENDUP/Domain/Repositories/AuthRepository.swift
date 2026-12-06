import Foundation

/// Authentication service (FR §13: OTP — request / verify / resend; Authentication — sign in / refresh / sign out).
/// The production implementation calls the lender's API; the app uses `MockAuthRepository` until then.
///
/// Errors: `RepositoryError` (customer-safe message + reference) for server failures,
/// `AuthFlowError` for rules the screens handle specifically.
protocol AuthRepository: Sendable {
    /// Sends a code to `phone` (8 digits, no country code). Also used for resend (FR-014).
    func requestCode(phone: String) async throws -> OTPChallenge

    /// The backend validates the code (FR-012) and creates or activates the account (AC-01).
    func verifyCode(challengeID: String, code: String) async throws -> OTPVerificationResult

    /// Records each accepted consent separately with its version (FR-033).
    func acceptConsents(_ consents: [RequiredConsent], session: AuthSession) async throws

    /// Exchanges the refresh token for a new session (FR-016). Throws `AuthFlowError.sessionExpired`.
    func refresh(_ session: AuthSession) async throws -> AuthSession

    /// Revokes the session on the server (FR-017). Local credentials are cleared regardless.
    func signOut(_ session: AuthSession) async throws
}
