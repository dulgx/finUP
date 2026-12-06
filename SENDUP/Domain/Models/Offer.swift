import Foundation

// Offer, contract, and disbursement models.
// Spec: docs/functional-requirements.md §7.11–7.13, §8.3, §12; AC-05, AC-06, AC-07.
// Every amount, rate, and date here is backend-provided and `confirmed` (design-system.md §6.4).
// The app displays and cross-checks them; it never invents contractual values (BR-006).

// MARK: - Offer

struct OfferFee: Identifiable, Hashable, Sendable {
    enum Timing: String, Hashable, Sendable {
        /// Taken from the loan amount before it reaches the customer's account.
        case deductedAtDisbursement
        /// Paid on top of the installments.
        case addedToRepayment
    }

    let id: String
    let name: String
    let amount: Decimal
    let timing: Timing
}

/// A material condition that must be visible on the offer screen itself (FR-094).
struct MaterialTerm: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let body: String
    let systemImage: String
}

enum RepaymentMethod: String, Hashable, Sendable {
    case annuity
    case equalPrincipal

    var label: String {
        switch self {
        case .annuity:        "Тэнцүү төлөлттэй"
        case .equalPrincipal: "Үндсэн зээл тэнцүү"
        }
    }

    /// Same wording, used by the application calculator.
    var title: String { label }
}

/// The final approved offer (FR-091 … FR-098). Immutable: a changed offer arrives as a new `version`.
struct LoanOffer: Identifiable, Hashable, Sendable {
    let id: String
    /// Acceptance is linked to this exact version of the terms (FR-098, AC-05).
    let version: Int
    let applicationReference: String
    let productName: String
    let principal: Decimal
    let termMonths: Int
    /// Monthly nominal rate in percent, e.g. 2.4 = 2.4% per month.
    let monthlyRatePercent: Decimal
    /// Effective annual rate including fees, as calculated by the backend.
    /// TODO(Compliance): confirm the regulatory formula and label ("Бодит өртөг" vs "Жилийн бодит хүү").
    let effectiveAnnualRatePercent: Decimal
    let repaymentMethod: RepaymentMethod
    let fees: [OfferFee]
    /// Contractual dates and amounts (FR-093).
    let schedule: [Installment]
    let issuedAt: Date
    /// `nil` when the offer does not expire (FR-095).
    let expiresAt: Date?
    let materialTerms: [MaterialTerm]

    var firstPaymentDate: Date? { schedule.first?.dueDate }
    var cost: OfferCostSummary { OfferCostSummary(offer: self) }
}

/// Total cost disclosure derived from the backend schedule and fees (FR-092).
/// All arithmetic is `Decimal`; nothing is rounded except where the backend already did.
struct OfferCostSummary: Hashable, Sendable {
    let principal: Decimal
    let totalInterest: Decimal
    let totalFees: Decimal
    /// Fees taken before the money reaches the customer.
    let upfrontFees: Decimal
    /// Everything the customer pays back: installments + fees added to repayment.
    let totalRepayable: Decimal
    /// Interest + all fees — the price of the loan.
    let totalCost: Decimal
    /// What actually arrives in the customer's account.
    let netDisbursed: Decimal
    let smallestInstallment: Decimal
    let largestInstallment: Decimal
    /// The schedule's principal parts add up to the approved amount. A mismatch means the
    /// offer must not be accepted — the app shows an error instead of a wrong disclosure.
    let isConsistent: Bool

    init(offer: LoanOffer) {
        let installments = offer.schedule
        let scheduledPrincipal = installments.reduce(Decimal(0)) { $0 + $1.principal }
        let scheduledTotal = installments.reduce(Decimal(0)) { $0 + $1.amount }
        totalInterest = installments.reduce(Decimal(0)) { $0 + $1.interest }
        totalFees = offer.fees.reduce(Decimal(0)) { $0 + $1.amount }
        upfrontFees = offer.fees.filter { $0.timing == .deductedAtDisbursement }
            .reduce(Decimal(0)) { $0 + $1.amount }
        principal = offer.principal
        totalRepayable = scheduledTotal + (totalFees - upfrontFees)
        totalCost = totalInterest + totalFees
        netDisbursed = offer.principal - upfrontFees
        smallestInstallment = installments.map(\.amount).min() ?? 0
        largestInstallment = installments.map(\.amount).max() ?? 0
        isConsistent = !installments.isEmpty
            && scheduledPrincipal == offer.principal
            && installments.allSatisfy { $0.amount == $0.principal + $0.interest }
            && netDisbursed > 0
    }

    /// Installments differ only by rounding (annuity) or not at all.
    var hasEqualInstallments: Bool { largestInstallment - smallestInstallment <= 1 }
}

/// Offer arithmetic. The backend is the source of truth; these functions are used by the mock
/// backend and to cross-check what the server sends. Decimal only — never `Double`.
enum OfferMath {
    /// Whole-tugrik rounding, matching `MoneyFormat`.
    static func roundToTugrik(_ value: Decimal) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }

    private static func round(_ value: Decimal, scale: Int) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }

    /// Fixed annuity installment: P·r·(1+r)ⁿ / ((1+r)ⁿ − 1), rounded to whole tugrik.
    static func annuityInstallment(principal: Decimal, monthlyRatePercent: Decimal, months: Int) -> Decimal {
        guard months > 0 else { return principal }
        let r = monthlyRatePercent / 100
        guard r > 0 else { return roundToTugrik(principal / Decimal(months)) }
        let growth = pow(1 + r, months)
        return roundToTugrik(principal * r * growth / (growth - 1))
    }

    /// Annuity schedule with whole-tugrik interest; the last installment absorbs rounding so
    /// principal parts sum exactly to `principal`.
    static func annuitySchedule(principal: Decimal, monthlyRatePercent: Decimal, months: Int,
                                firstDueDate: Date, calendar: Calendar) -> [Installment] {
        let r = monthlyRatePercent / 100
        let payment = annuityInstallment(principal: principal, monthlyRatePercent: monthlyRatePercent, months: months)
        var remaining = principal
        var result: [Installment] = []
        for i in 0..<months {
            let interest = roundToTugrik(remaining * r)
            let principalPart = i == months - 1 ? remaining : min(payment - interest, remaining)
            result.append(Installment(
                id: "offer-inst-\(i + 1)", number: i + 1,
                dueDate: calendar.date(byAdding: .month, value: i, to: firstDueDate) ?? firstDueDate,
                amount: principalPart + interest, principal: principalPart, interest: interest,
                status: .upcoming))
            remaining -= principalPart
        }
        return result
    }

    /// Effective annual rate from monthly compounding only (no fees): (1 + r)¹² − 1, in percent.
    static func compoundedAnnualRatePercent(monthlyRatePercent: Decimal) -> Decimal {
        round((pow(1 + monthlyRatePercent / 100, 12) - 1) * 100, scale: 2)
    }

    /// Effective annual rate including fees, in percent: the monthly internal rate of return `i`
    /// that equates the net amount received with the discounted installments, annualized as
    /// (1 + i)¹² − 1. Solved by bisection in `Decimal`.
    ///
    /// TODO(Compliance): confirm the Mongolian regulatory definition (FRC) — day-count basis,
    /// which fees are included, and the rounding of the published figure.
    static func effectiveAnnualRatePercent(netAdvance: Decimal, installments: [Decimal]) -> Decimal {
        guard netAdvance > 0, !installments.isEmpty else { return 0 }
        func presentValue(_ i: Decimal) -> Decimal {
            var factor = Decimal(1), total = Decimal(0)
            for amount in installments {
                factor = round(factor * (1 + i), scale: 12)
                total += amount / factor
            }
            return total
        }
        // PV falls as the rate rises; find i where PV == netAdvance.
        var low = Decimal(0), high = Decimal(1)
        if presentValue(low) <= netAdvance { return 0 }
        for _ in 0..<48 {
            let mid = round((low + high) / 2, scale: 12)
            if presentValue(mid) > netAdvance { low = mid } else { high = mid }
        }
        let monthly = (low + high) / 2
        return round((pow(1 + monthly, 12) - 1) * 100, scale: 2)
    }

    /// "2.4%", "35.12%" — pinned locale so the decimal separator never changes with region.
    static func percentText(_ value: Decimal) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US"))
            .grouping(.never).precision(.fractionLength(0...2))) + "%"
    }
}

/// Record of the customer's explicit acceptance (FR-096, FR-098).
struct OfferAcceptance: Hashable, Sendable {
    let offerID: String
    let offerVersion: Int
    let contractID: String
    let acceptedAt: Date
}

// MARK: - Contract

struct ContractSection: Identifiable, Hashable, Sendable {
    let id: String
    let heading: String
    let body: String
}

/// A contract acknowledgement. Required ones gate signing; optional ones (marketing) never do
/// and are shown separately (FR-102).
struct ContractConsent: Identifiable, Hashable, Sendable {
    let id: String
    let text: String
    let isRequired: Bool
}

/// Contract generated by the backend from the accepted offer (FR-100).
struct LoanContract: Identifiable, Hashable, Sendable {
    let id: String
    let number: String
    let offerID: String
    let offerVersion: Int
    let title: String
    let sections: [ContractSection]
    let consents: [ContractConsent]
    let generatedAt: Date

    var requiredConsentIDs: Set<String> { Set(consents.filter(\.isRequired).map(\.id)) }

    /// Plain-text rendering for share / download placeholders.
    var plainText: String {
        ([title, number] + sections.map { "\($0.heading)\n\($0.body)" }).joined(separator: "\n\n")
    }
}

/// One-time-code challenge for the e-signature (FR-103).
struct SigningChallenge: Hashable, Sendable {
    let id: String
    let maskedPhone: String
    let codeLength: Int
    let expiresAt: Date
    let resendAvailableAt: Date
}

/// Backend-verified signature (FR-104).
struct SignedContract: Hashable, Sendable {
    let contractID: String
    let number: String
    let signedAt: Date
}

enum SignatureResult: Hashable, Sendable {
    case signed(SignedContract)
    case invalidCode(attemptsRemaining: Int)
    case codeExpired
    /// Too many wrong codes; the backend blocks signing for a while.
    case locked
}

// MARK: - Disbursement

/// An eligible destination account (FR-108). The full account number never reaches the app.
struct BankAccount: Identifiable, Hashable, Sendable {
    let id: String
    let bankName: String
    let holderName: String
    /// Last four digits only.
    let lastDigits: String
    /// Verified accounts in the customer's own name are eligible (FR-108).
    let isVerified: Bool

    var maskedNumber: String { Self.mask(lastDigits) }

    /// "•••• 4821". Keeps at most the last four digits of whatever it is given.
    static func mask(_ number: String) -> String {
        let digits = number.filter(\.isNumber)
        return "•••• " + String(digits.suffix(4))
    }
}

/// FR-110. Unknown backend values decode to `.unknown` and are never shown as success.
enum DisbursementStatus: String, ForwardCompatibleStatus {
    case pending
    case processing
    case disbursed
    case failed
    case unknown
}

struct Disbursement: Identifiable, Hashable, Sendable {
    let id: String
    /// Customer-visible reference (FR-111).
    let reference: String
    let amount: Decimal
    let account: BankAccount
    let status: DisbursementStatus
    let requestedAt: Date
    let updatedAt: Date
    /// Set only when the backend confirms the transfer.
    let completedAt: Date?
    /// Customer-safe reason for a failure.
    let failureReason: String?
    /// The backend allows a new attempt (FR-112, AC-07).
    let retryAllowed: Bool
}
