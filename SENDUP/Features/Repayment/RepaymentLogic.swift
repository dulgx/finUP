import Foundation

// Pure repayment logic — no SwiftUI, unit-tested in SENDUPTests/RepaymentTests.swift.
// Spec: FR-134 … FR-146, FR §9.3, AC-08, AC-10

// MARK: - Custom amount validation (FR-144)

enum AmountValidationError: Error, Hashable, Sendable {
    case empty
    /// Not a whole-tögrög number.
    case invalid
    case belowMinimum(Decimal)
    case aboveMaximum(Decimal)

    /// Customer-facing message. Bounds are customer-specific (max = outstanding), so they honor discreet mode.
    func message(hidden: Bool) -> String {
        switch self {
        case .empty:                 "Төлөх дүнгээ оруулна уу."
        case .invalid:               "Зөвхөн бүхэл тоо оруулна уу."
        case .belowMinimum(let min): "Хамгийн багадаа \(MoneyFormat.amount(min, hidden: hidden)) төлнө."
        case .aboveMaximum(let max): "Үлдэгдлээс их дүн төлөх боломжгүй (\(MoneyFormat.amount(max, hidden: hidden)))."
        }
    }
}

enum RepaymentAmountValidator {
    /// Characters a customer may type or paste around the digits: grouping, spaces, the currency sign.
    private static let ignorable: Set<Character> = [",", " ", "\u{00A0}", "\u{202F}", "₮"]

    /// "1,250,000 ₮" → 1250000. `nil` for anything that is not a whole, non-negative number.
    static func parse(_ input: String) -> Decimal? {
        let digits = input.filter { !ignorable.contains($0) }
        guard !digits.isEmpty, digits.allSatisfy(\.isASCIIDigit), digits.count <= 15 else { return nil }
        return Decimal(string: digits)
    }

    static func validate(_ input: String, range: ClosedRange<Decimal>) -> Result<Decimal, AmountValidationError> {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return .failure(.empty) }
        guard let value = parse(trimmed) else { return .failure(.invalid) }
        if value < range.lowerBound { return .failure(.belowMinimum(range.lowerBound)) }
        if value > range.upperBound { return .failure(.aboveMaximum(range.upperBound)) }
        return .success(value)
    }

    /// Live grouping while typing: "1250000" → "1,250,000". Leaves unparseable input untouched
    /// so validation can explain it.
    static func formatInput(_ input: String) -> String {
        guard let value = parse(input) else { return input }
        return value.formatted(.number.locale(Locale(identifier: "en_US")).grouping(.automatic))
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}

// MARK: - Amount choice (FR-134, FR-146)

enum AmountResolution: Hashable, Sendable {
    case ready(Decimal)
    case invalid(AmountValidationError)
    /// Full settlement chosen but no quote loaded yet.
    case quoteRequired
    /// The quote's validity window has passed — a fresh one is required (FR-146).
    case quoteExpired
    case unavailable
}

enum RepaymentAmountResolver {
    /// Choices offered for these options, most urgent first.
    static func purposes(for options: RepaymentOptions) -> [RepaymentPurpose] {
        var result: [RepaymentPurpose] = []
        if let overdue = options.overdueAmount, overdue > 0 { result.append(.overdue) }
        if options.nextInstallment != nil { result.append(.nextInstallment) }
        if options.customRange != nil { result.append(.custom) }
        if options.allowsEarlySettlement { result.append(.fullSettlement) }
        return result
    }

    /// Overdue first (FR §8.5), otherwise the next installment.
    static func defaultPurpose(for options: RepaymentOptions) -> RepaymentPurpose? {
        purposes(for: options).first
    }

    /// The amount to pay. Settlement amounts come only from a server quote, never computed here.
    static func resolve(_ purpose: RepaymentPurpose, options: RepaymentOptions, customInput: String,
                        quote: SettlementQuote?, now: Date) -> AmountResolution {
        switch purpose {
        case .overdue:
            guard let amount = options.overdueAmount, amount > 0 else { return .unavailable }
            return .ready(amount)
        case .nextInstallment:
            guard let installment = options.nextInstallment else { return .unavailable }
            return .ready(installment.amount)
        case .custom:
            guard let range = options.customRange else { return .unavailable }
            switch RepaymentAmountValidator.validate(customInput, range: range) {
            case .success(let value): return .ready(value)
            case .failure(let error): return .invalid(error)
            }
        case .fullSettlement:
            guard options.allowsEarlySettlement else { return .unavailable }
            guard let quote, quote.loanId == options.loanId else { return .quoteRequired }
            guard quote.validUntil > now else { return .quoteExpired }
            return .ready(quote.amount)
        }
    }
}

// MARK: - Payment status → UI (FR-139, FR-141, §9.3)

/// What the status screen shows. Only `.succeeded` may look paid.
enum PaymentPhase: Hashable, Sendable {
    /// Waiting for the provider or backend. Never shown as paid.
    case processing(PaymentStatus)
    /// The customer must act (open a bank app, make a transfer) before anything happens.
    case requiresAction(PaymentNextAction)
    /// Backend-confirmed.
    case succeeded
    /// `failed` or `expired` — the outcome is known, so a new attempt is safe (FR-143).
    case failed(PaymentStatus)
    /// `reversed` or `refunded`.
    case reversed(PaymentStatus)
    /// A status this app version does not know. Not success, not failure, no retry.
    case unresolved

    init(intent: PaymentIntent) {
        switch intent.status {
        case .created, .pending:
            if let action = intent.nextAction {
                self = .requiresAction(action)
            } else {
                self = .processing(intent.status)
            }
        case .processing:          self = .processing(.processing)
        case .succeeded:           self = .succeeded
        case .failed, .expired:    self = .failed(intent.status)
        case .reversed, .refunded: self = .reversed(intent.status)
        case .unknown:             self = .unresolved
        }
    }

    /// FR-141, BR-008: a paid look requires a backend-confirmed `succeeded`.
    var showsPaid: Bool { self == .succeeded }

    /// Keep asking the backend automatically.
    var shouldPoll: Bool {
        if case .processing = self { return true }
        return false
    }

    /// No further status change is expected.
    var isFinal: Bool {
        switch self {
        case .succeeded, .failed, .reversed: true
        case .processing, .requiresAction, .unresolved: false
        }
    }

    var allowsNewAttempt: Bool {
        if case .failed(let status) = self { return status.allowsRetry }
        return false
    }
}

// MARK: - Idempotent retry (FR-142, FR-143, AC-10)

enum PaymentRetryDecision: Hashable, Sendable {
    /// Outcome unknown (lost response, timeout): resubmit with the **same** key. The backend returns the
    /// existing intent if it was created, so nothing is charged twice.
    case resubmitSameKey
    /// Outcome known and unsuccessful: a fresh attempt with a **new** key.
    case startNewAttempt
    /// Payment in flight or done — retrying could double-charge.
    case notAllowed
}

enum PaymentRetryPolicy {
    /// - Parameter lastKnownStatus: the latest backend status of this attempt, `nil` if the backend never answered.
    static func decision(lastKnownStatus: PaymentStatus?) -> PaymentRetryDecision {
        guard let status = lastKnownStatus else { return .resubmitSameKey }
        return status.allowsRetry ? .startNewAttempt : .notAllowed
    }
}

/// Holds the idempotency key of the current payment attempt.
struct PaymentAttemptKey: Hashable, Sendable {
    private(set) var current: String?

    /// The key for a submission: the existing one for this attempt, or a newly generated one.
    mutating func keyForSubmission(_ make: () -> String) -> String {
        if let current { return current }
        let key = make()
        current = key
        return key
    }

    /// Applies the retry policy. A new attempt discards the old key; otherwise it is kept.
    @discardableResult
    mutating func prepareRetry(lastKnownStatus: PaymentStatus?) -> PaymentRetryDecision {
        let decision = PaymentRetryPolicy.decision(lastKnownStatus: lastKnownStatus)
        if decision == .startNewAttempt { current = nil }
        return decision
    }
}

// MARK: - Polling

struct PaymentPollPolicy: Hashable, Sendable {
    var interval: Duration
    /// After this many checks without a final answer, the screen says the result is delayed —
    /// it never guesses success or failure (AC-10).
    var maxAttempts: Int

    static let standard = PaymentPollPolicy(interval: .seconds(2), maxAttempts: 8)
}

// MARK: - Copy

extension RepaymentPurpose {
    var title: String {
        switch self {
        case .nextInstallment: "Дараагийн төлөлт"
        case .overdue:         "Хугацаа хэтэрсэн дүн"
        case .custom:          "Өөр дүн"
        case .fullSettlement:  "Зээлээ бүрэн хаах"
        }
    }
}

enum RepaymentDateFormat {
    /// "2026 оны 12-р сарын 5, 09:05" — built from components (mn_MN renders Roman-numeral months).
    nonisolated static func dateTime(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return "\(c.year ?? 0) оны \(c.month ?? 0)-р сарын \(c.day ?? 0), "
            + String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// "09:05"
    nonisolated static func time(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
