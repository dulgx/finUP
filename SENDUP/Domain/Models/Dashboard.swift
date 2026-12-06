import Foundation

// Customer-facing financial models. Spec: docs/functional-requirements.md §12
// All amounts are backend-provided `Decimal`s — the app never computes balances (BR-006).

struct Installment: Identifiable, Hashable, Sendable {
    enum Status: String, Sendable, CaseIterable {
        case paid, upcoming, due, overdue
    }

    let id: String
    let number: Int
    let dueDate: Date
    let amount: Decimal
    let principal: Decimal
    let interest: Decimal
    let status: Status
}

struct OverdueInfo: Hashable, Sendable {
    let amount: Decimal
    let daysOverdue: Int
    /// Late charges as confirmed by the loan system; `nil` when not yet confirmed (FR §8.5).
    let confirmedCharges: Decimal?
}

struct Loan: Identifiable, Hashable, Sendable {
    let id: String
    let productName: String
    let contractNumber: String
    let principal: Decimal
    let outstanding: Decimal
    let paidPrincipal: Decimal
    /// Monthly nominal rate in percent, e.g. 2.4 = 2.4% per month.
    let monthlyRatePercent: Decimal
    let termMonths: Int
    let disbursedAt: Date
    let status: LoanStatus
    let schedule: [Installment]
    let overdue: OverdueInfo?
    /// Balance freshness (FR-129, BR-012).
    let asOf: Date

    var nextInstallment: Installment? {
        schedule.first { $0.status != .paid }
    }

    /// Paid principal ÷ principal, as provided by the backend. 0…1.
    var repaymentProgress: Double {
        guard principal > 0 else { return 0 }
        let ratio = (paidPrincipal / principal) as NSDecimalNumber
        return min(max(ratio.doubleValue, 0), 1)
    }

    var paidInstallments: Int { schedule.filter { $0.status == .paid }.count }

    /// Installments not yet paid, counted from the schedule so it always matches `paidInstallments`.
    var remainingInstallments: Int { max(schedule.count - paidInstallments, 0) }

    /// Share of principal repaid, in percent, half-up to one decimal ("33.3"). Clamped to 0…100.
    var paidPrincipalPercent: Decimal {
        guard principal > 0 else { return 0 }
        var value = min(max(paidPrincipal / principal * 100, 0), 100), result = Decimal()
        NSDecimalRound(&result, &value, 1, .plain)
        return result
    }
}

struct ApplicationSummary: Identifiable, Hashable, Sendable {
    let id: String
    /// Customer-visible reference number (FR-058, FR-066).
    let reference: String
    let productName: String
    let requestedAmount: Decimal
    let termMonths: Int
    let status: ApplicationStatus
    let updatedAt: Date
    /// Approved customer-facing next step, if any (FR-086, FR-089).
    let nextStep: String?
}

struct Eligibility: Hashable, Sendable {
    /// Pre-qualified, indicative amount — never final approval (FR-044, BR-002).
    let indicativeLimit: Decimal?
    let explanation: String
}

struct LoanProduct: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let tagline: String
    let minAmount: Decimal
    let maxAmount: Decimal
    let maxTermMonths: Int
    let monthlyRateFromPercent: Decimal
    /// Eligibility criteria shown before applying (FR-041). Customer-facing wording.
    /// TODO(Product): must come from the backend product configuration; mock copy until then.
    var requirements: [String] = []
}

struct ActivityItem: Identifiable, Hashable, Sendable {
    enum Kind: String, Sendable { case repayment, disbursement, fee, refund }

    let id: String
    let kind: Kind
    let title: String
    /// Signed: negative = money paid by the customer, positive = money received.
    let amount: Decimal
    let date: Date
    let status: PaymentStatus
}

struct DashboardSnapshot: Hashable, Sendable {
    let customerFirstName: String
    let loans: [Loan]
    let application: ApplicationSummary?
    let eligibility: Eligibility?
    let products: [LoanProduct]
    let recentActivity: [ActivityItem]
    let asOf: Date
}
