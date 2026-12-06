import Foundation

// Client-side loan estimate. Spec: FR §7.6, design-system.md §9, AC-03.
//
// Method: EQUAL PRINCIPAL (тэнцүү үндсэн төлбөрт), the same method as the mock loan schedule.
//   - Monthly principal  = round(P / n) to whole ₮; the last installment absorbs the rounding remainder,
//                          so the principal parts always add up to P exactly.
//   - Monthly interest   = round(remaining balance × monthly nominal rate), whole ₮, each month.
//   - Period convention  = one calendar month per period, no day count, no holidays, no partial first period.
//   - Fee                = round(P × feePercent), paid once, not financed.
//   - Rounding           = half up to whole tögrög (NSDecimalRound `.plain`), on every line, never on totals.
// Everything is `Decimal`. This is an ESTIMATE (`AmountProvenance.estimated`); the backend's offer
// is the only authoritative figure (FR-050, FR-053, BR-006).

enum RepaymentMethod: String, Hashable, Sendable {
    case equalPrincipal = "equal_principal"

    var title: String {
        switch self {
        case .equalPrincipal: "Үндсэн төлбөр тэнцүү"
        }
    }
}

/// Amount / term rules the calculator enforces for one product (FR-048, FR-049).
struct CalculatorRules: Hashable, Sendable {
    let minAmount: Decimal
    let maxAmount: Decimal
    let amountStep: Decimal
    let termOptions: [Int]
    let monthlyRatePercent: Decimal
    let feePercent: Decimal
    let method: RepaymentMethod

    /// Standard term choices; the product's maximum caps them.
    static let standardTerms = [3, 6, 9, 12, 18, 24, 30, 36]

    /// Rules for a product.
    ///
    /// TODO(SENDUP): amount step, allowed terms, fee and repayment method must come from the backend
    /// product configuration (BR-001). `LoanProduct` does not carry them yet, so these are defaults.
    static func make(for product: LoanProduct) -> CalculatorRules {
        var terms = standardTerms.filter { $0 <= product.maxTermMonths }
        if terms.isEmpty { terms = [max(product.maxTermMonths, 1)] }
        return CalculatorRules(minAmount: product.minAmount, maxAmount: product.maxAmount,
                               amountStep: 100_000, termOptions: terms,
                               monthlyRatePercent: product.monthlyRateFromPercent,
                               feePercent: 0, method: .equalPrincipal)
    }

    /// Clamps to the range and snaps to the nearest step counted from `minAmount`.
    func snapped(_ amount: Decimal) -> Decimal {
        guard amountStep > 0 else { return clamped(amount) }
        let steps = LoanCalculator.roundToTugrik((clamped(amount) - minAmount) / amountStep)
        return clamped(minAmount + steps * amountStep)
    }

    func clamped(_ amount: Decimal) -> Decimal {
        min(max(amount, minAmount), maxAmount)
    }

    /// Number of slider positions minus one.
    var stepCount: Int {
        guard amountStep > 0, maxAmount > minAmount else { return 0 }
        return NSDecimalNumber(decimal: LoanCalculator.roundDown((maxAmount - minAmount) / amountStep)).intValue
    }

    func stepIndex(of amount: Decimal) -> Int {
        guard amountStep > 0 else { return 0 }
        let index = NSDecimalNumber(decimal: (snapped(amount) - minAmount) / amountStep).intValue
        return min(max(index, 0), stepCount)
    }

    func amount(atStep index: Int) -> Decimal {
        snapped(minAmount + Decimal(min(max(index, 0), stepCount)) * amountStep)
    }

    /// Mid-range amount, snapped — a neutral starting point that is never the maximum.
    var defaultAmount: Decimal { snapped((minAmount + maxAmount) / 2) }

    var defaultTerm: Int { termOptions.contains(12) ? 12 : (termOptions.last ?? 1) }

    /// Nearest allowed term (used when switching products keeps the previous choice).
    func nearestTerm(to term: Int) -> Int {
        termOptions.min { abs($0 - term) < abs($1 - term) } ?? defaultTerm
    }

    /// Annual nominal rate = monthly × 12 (not the effective rate).
    var annualNominalRatePercent: Decimal { monthlyRatePercent * 12 }
}

struct EstimateInstallment: Identifiable, Hashable, Sendable {
    let number: Int
    let principal: Decimal
    let interest: Decimal
    /// Balance after this installment.
    let remaining: Decimal

    var id: Int { number }
    var payment: Decimal { principal + interest }
}

struct LoanEstimate: Hashable, Sendable {
    let principal: Decimal
    let termMonths: Int
    let monthlyRatePercent: Decimal
    let method: RepaymentMethod
    let fee: Decimal
    let schedule: [EstimateInstallment]

    /// With equal principal the first installment is the largest.
    var firstPayment: Decimal { schedule.first?.payment ?? 0 }
    var lastPayment: Decimal { schedule.last?.payment ?? 0 }
    var totalInterest: Decimal { schedule.reduce(0) { $0 + $1.interest } }
    var totalRepayment: Decimal { principal + totalInterest + fee }
}

enum LoanCalculator {
    /// Pure estimate. Invalid input (non-positive amount or term) yields an empty schedule.
    static func estimate(amount: Decimal, termMonths: Int, monthlyRatePercent: Decimal,
                         feePercent: Decimal = 0, method: RepaymentMethod = .equalPrincipal) -> LoanEstimate {
        guard amount > 0, termMonths > 0, monthlyRatePercent >= 0 else {
            return LoanEstimate(principal: max(amount, 0), termMonths: max(termMonths, 0),
                                monthlyRatePercent: monthlyRatePercent, method: method, fee: 0, schedule: [])
        }
        let principal = roundToTugrik(amount)
        let rate = monthlyRatePercent / 100
        let monthlyPrincipal = roundToTugrik(principal / Decimal(termMonths))

        var remaining = principal
        var schedule: [EstimateInstallment] = []
        schedule.reserveCapacity(termMonths)
        for number in 1...termMonths {
            let interest = roundToTugrik(remaining * rate)
            let principalPart = number == termMonths ? remaining : min(monthlyPrincipal, remaining)
            remaining -= principalPart
            schedule.append(EstimateInstallment(number: number, principal: principalPart,
                                                interest: interest, remaining: remaining))
        }
        return LoanEstimate(principal: principal, termMonths: termMonths,
                            monthlyRatePercent: monthlyRatePercent, method: method,
                            fee: roundToTugrik(principal * feePercent / 100), schedule: schedule)
    }

    static func estimate(amount: Decimal, termMonths: Int, rules: CalculatorRules) -> LoanEstimate {
        estimate(amount: amount, termMonths: termMonths, monthlyRatePercent: rules.monthlyRatePercent,
                 feePercent: rules.feePercent, method: rules.method)
    }

    /// Half up to whole tögrög (`NSDecimalRound` `.plain`).
    static func roundToTugrik(_ value: Decimal) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }

    static func roundDown(_ value: Decimal) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, 0, .down)
        return result
    }
}

/// "2.4%" — percent with up to two decimals and a dot separator, independent of device locale.
enum PercentFormat {
    static func text(_ value: Decimal) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US")).grouping(.never)
            .precision(.fractionLength(0...2))) + "%"
    }
}
