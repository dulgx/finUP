import Foundation

/// Offer → contract → disbursement (FR §7.11–7.13, §8.3, FR §13 Offers / Contracts / Disbursements).
/// The production implementation calls the lender's API; Phase 05 uses `MockOfferRepository`.
///
/// Errors: customer-safe `RepositoryError` (message + support reference) for server failures,
/// `OfferFlowError` for business rules the UI must react to specifically.
protocol OfferRepository: Sendable {
    func loadOffer(applicationReference: String) async throws -> LoanOffer

    /// Accepts exactly `version` of the offer (FR-098). Throws `OfferFlowError.offerExpired`
    /// when the offer has expired (AC-05) and `.offerChanged` when a newer version exists (FR-099).
    func acceptOffer(id: String, version: Int) async throws -> OfferAcceptance

    func declineOffer(id: String, version: Int) async throws

    func loadContract(id: String) async throws -> LoanContract

    /// Sends a one-time code to the customer's registered phone.
    func requestSigningCode(contractID: String) async throws -> SigningChallenge

    /// The backend verifies the code and the signature (FR-104). Only `.signed` allows disbursement (AC-06).
    func verifySignature(contractID: String, challengeID: String, code: String) async throws -> SignatureResult

    func loadDisbursementAccounts() async throws -> [BankAccount]

    /// Starts disbursement. The same `idempotencyKey` must return the same disbursement
    /// instead of creating a second one (FR-113, AC-07).
    func startDisbursement(contractID: String, accountID: String, idempotencyKey: String) async throws -> Disbursement

    func disbursementStatus(id: String) async throws -> Disbursement
}

enum OfferFlowError: Error, Hashable, Sendable {
    /// The offer can no longer be accepted without backend renewal (AC-05).
    case offerExpired
    /// The backend has a newer version; the customer must review it again (FR-099).
    case offerChanged
}
