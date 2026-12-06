import Foundation

/// Repayment API (FR §13: Payments). Phase 06 uses `MockPaymentRepository`.
///
/// ### Idempotency contract (FR-142, BR-007, AC-10)
/// `submitPayment` must be idempotent per `PaymentRequest.idempotencyKey`:
/// - The first call with a key creates one payment intent and at most one charge.
/// - Any later call with the same key returns **that same intent** (its current status) and never
///   charges again — even if the first call's response was lost to a timeout.
/// - A new attempt (only after a known `failed` / `expired` outcome, FR-143) uses a new key.
protocol PaymentRepository: Sendable {
    /// Amounts due, custom-amount bounds, and channels for one loan (FR-134, FR-136).
    func repaymentOptions(for loan: Loan) async throws -> RepaymentOptions
    /// A fresh full-settlement quote from the loan system (FR-146).
    func settlementQuote(for loan: Loan) async throws -> SettlementQuote
    /// Creates (or, for a repeated key, returns) the payment intent.
    func submitPayment(_ request: PaymentRequest) async throws -> PaymentIntent
    /// The authoritative backend status of an intent (FR-141).
    func paymentStatus(intentId: String) async throws -> PaymentIntent
}
