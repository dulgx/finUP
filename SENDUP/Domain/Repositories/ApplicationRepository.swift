import Foundation

/// Loan application API (FR §13: Products, Applications, KYC, Consents).
/// Phase 04 uses `MockApplicationRepository`.
///
/// Errors: customer-safe failures are thrown as `RepositoryError`; loss of connectivity
/// surfaces as `URLError` (`.notConnectedToInternet`, `.networkConnectionLost`, …) so the UI
/// can explain which actions are unavailable (FR-193).
protocol ApplicationRepository: Sendable {
    /// Products, prefill data, and current consent texts.
    func loadSetup() async throws -> ApplicationSetup

    /// Uploads one captured identity-document image. Returns the backend document ID (FR-029).
    func uploadDocument(_ side: DocumentSide) async throws -> String

    /// Starts identity verification and returns the authoritative result (FR-024–FR-027, AC-02).
    func verifyIdentity(registerNumber: String, documentIDs: [DocumentSide: String]) async throws
        -> IdentityVerificationResult

    /// Creates the application. Must be idempotent on `submission.idempotencyKey` (FR-064, AC-04).
    func submit(_ submission: ApplicationSubmission) async throws -> ApplicationReceipt

    /// Latest status and milestones of one application (FR-084, FR-085).
    func loadApplication(id: String) async throws -> ApplicationDetail
}

extension Error {
    /// True for errors that mean "no connection" rather than "the server said no" (FR-193).
    var isConnectivityError: Bool {
        guard let error = self as? URLError else { return false }
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
             .internationalRoamingOff, .cannotConnectToHost, .timedOut:
            return true
        default:
            return false
        }
    }
}
