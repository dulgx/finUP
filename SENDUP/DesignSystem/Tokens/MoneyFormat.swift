import Foundation

/// The single money format for the whole app: `10,000,000 ₮`.
/// Spec: docs/design-system.md §3.1
///
/// - Storage is `Decimal`, never `Double`.
/// - 0 fraction digits, `,` grouping, `₮` after a non-breaking space.
/// - Display rounding only; the server value is the source of truth.
enum MoneyFormat {
    /// U+00A0 — keeps `₮` on the same line as the number.
    static let nonBreakingSpace = "\u{00A0}"
    /// U+2212 — typographic minus, same width as `+`.
    static let minusSign = "\u{2212}"
    static let symbol = "₮"
    static let maskedAmount = "•••••"

    // Pinned locale: output must not change with the device's region settings.
    private static let number = Decimal.FormatStyle
        .number
        .locale(Locale(identifier: "en_US"))
        .grouping(.automatic)
        .precision(.fractionLength(0))
        .rounded(rule: .toNearestOrAwayFromZero)

    /// "10,000,000 ₮"
    static func amount(_ value: Decimal) -> String {
        value.formatted(number) + nonBreakingSpace + symbol
    }

    /// Transaction lists: "+5,000,000 ₮" / "−450,000 ₮" / "0 ₮"
    static func signed(_ value: Decimal) -> String {
        guard roundedValue(value) != 0 else { return amount(0) }
        let sign = value < 0 ? minusSign : "+"
        return sign + amount(value.magnitude)
    }

    /// Discreet mode: "••••• ₮"
    static var masked: String {
        maskedAmount + nonBreakingSpace + symbol
    }

    /// What VoiceOver says for an amount.
    ///
    /// TODO(SENDUP): decide how Mongolian VoiceOver should read amounts.
    /// Current baseline reads the formatted digits: "10,000,000 төгрөг".
    /// Options to consider:
    ///   A) digits + "төгрөг" (current) — exact, but long numbers are tedious to hear
    ///   B) magnitude words — "10 сая төгрөг", "1 тэрбум 250 сая төгрөг"
    ///   C) B for whole millions, A otherwise — short when possible, never lossy
    /// Also decide how negatives are read ("хасах 450,000 төгрөг"?).
    static func spoken(_ value: Decimal) -> String {
        value.formatted(number) + " төгрөг"
    }

    /// Value after display rounding — use when a check must agree with what the user sees.
    static func roundedValue(_ value: Decimal) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }
}
