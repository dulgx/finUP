import Foundation

// Transaction history. Spec: docs/functional-requirements.md §7.18 (FR-155 … FR-161)

/// One money movement on a customer's loans, as recorded by the backend (FR-155, FR-156).
struct Transaction: Identifiable, Hashable, Sendable {
    enum Kind: String, Hashable, Sendable, CaseIterable {
        case repayment, disbursement, fee, refund
    }

    let id: String
    let kind: Kind
    let title: String
    /// Signed: negative = paid by the customer, positive = received by the customer.
    let amount: Decimal
    let date: Date
    let status: PaymentStatus
    /// Customer-visible reference (FR-156).
    let reference: String
    let loanContractNumber: String
    /// Payment channel, when the transaction went through one.
    let methodTitle: String?
}
