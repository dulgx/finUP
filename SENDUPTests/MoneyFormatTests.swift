import Foundation
import Testing
@testable import SENDUP

@Suite("MoneyFormat")
struct MoneyFormatTests {
    private let nbsp = "\u{00A0}"

    @Test("Formats amounts with comma grouping and ₮ suffix", arguments: [
        (Decimal(0), "0"),
        (Decimal(999), "999"),
        (Decimal(1_000), "1,000"),
        (Decimal(450_000), "450,000"),
        (Decimal(10_000_000), "10,000,000"),
        (Decimal(1_250_000_000), "1,250,000,000"),
    ])
    func amount(value: Decimal, digits: String) {
        #expect(MoneyFormat.amount(value) == digits + nbsp + "₮")
    }

    @Test("Rounds fractional input half away from zero")
    func rounding() {
        #expect(MoneyFormat.amount(Decimal(string: "1234.5")!) == "1,235" + nbsp + "₮")
        #expect(MoneyFormat.amount(Decimal(string: "1234.49")!) == "1,234" + nbsp + "₮")
    }

    @Test("Signed amounts use + and typographic minus")
    func signed() {
        #expect(MoneyFormat.signed(5_000_000) == "+5,000,000" + nbsp + "₮")
        #expect(MoneyFormat.signed(-450_000) == "\u{2212}450,000" + nbsp + "₮")
    }

    @Test("Zero has no sign, including values that round to zero")
    func signedZero() {
        #expect(MoneyFormat.signed(0) == "0" + nbsp + "₮")
        #expect(MoneyFormat.signed(Decimal(string: "0.4")!) == "0" + nbsp + "₮")
        #expect(MoneyFormat.signed(Decimal(string: "-0.4")!) == "0" + nbsp + "₮")
    }

    @Test("Symbol is attached with a non-breaking space")
    func nonBreakingSpace() {
        #expect(!MoneyFormat.amount(1_000).contains(" "))
        #expect(MoneyFormat.amount(1_000).hasSuffix(nbsp + "₮"))
    }

    @Test("Masked amount hides digits but keeps the symbol")
    func masked() {
        #expect(MoneyFormat.masked == "•••••" + nbsp + "₮")
        #expect(MoneyFormat.masked.rangeOfCharacter(from: .decimalDigits) == nil)
    }

    @Test("Spoken form names the currency")
    func spoken() {
        #expect(MoneyFormat.spoken(450_000).hasSuffix("төгрөг"))
        #expect(!MoneyFormat.spoken(450_000).contains("₮"))
    }
}
