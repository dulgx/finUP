import Foundation
import Testing
@testable import SENDUP

@Suite("Status models")
struct StatusTests {
    private struct Wrapper<S: Decodable>: Decodable { let status: S }

    private func decode<S: Decodable>(_ raw: String, as: S.Type) throws -> S {
        let json = Data(#"{"status":"\#(raw)"}"#.utf8)
        return try JSONDecoder().decode(Wrapper<S>.self, from: json).status
    }

    @Test("Known API values decode to their cases")
    func decodesKnownValues() throws {
        #expect(try decode("information_required", as: ApplicationStatus.self) == .informationRequired)
        #expect(try decode("due_soon", as: LoanStatus.self) == .dueSoon)
        #expect(try decode("succeeded", as: PaymentStatus.self) == .succeeded)
    }

    @Test("Unknown API values decode to .unknown instead of failing")
    func unknownValuesAreForwardCompatible() throws {
        #expect(try decode("brand_new_state", as: ApplicationStatus.self) == .unknown)
        #expect(try decode("brand_new_state", as: LoanStatus.self) == .unknown)
        #expect(try decode("brand_new_state", as: PaymentStatus.self) == .unknown)
    }

    @Test("Every status has a label and an icon — never color alone")
    func everyBadgeHasLabelAndIcon() {
        let badges = ApplicationStatus.allCases.map(\.badge)
            + LoanStatus.allCases.map(\.badge)
            + PaymentStatus.allCases.map(\.badge)
        for badge in badges {
            #expect(!badge.label.isEmpty)
            #expect(!badge.systemImage.isEmpty)
        }
    }

    @Test("Only a confirmed payment uses the success tone (FR-141, BR-008)",
          arguments: PaymentStatus.allCases)
    func onlyConfirmedPaymentLooksSuccessful(status: PaymentStatus) {
        #expect((status.badge.tone == .success) == status.isConfirmedPaid)
    }

    @Test("Retry is offered only once the payment outcome is known (FR-143)")
    func retryOnlyWhenOutcomeKnown() {
        #expect(PaymentStatus.failed.allowsRetry)
        #expect(PaymentStatus.expired.allowsRetry)
        for status in [PaymentStatus.created, .pending, .processing, .succeeded, .unknown] {
            #expect(!status.allowsRetry)
        }
    }

    @Test("Overdue and rejected states use the danger tone")
    func dangerStates() {
        #expect(LoanStatus.overdue.badge.tone == .danger)
        #expect(ApplicationStatus.rejected.badge.tone == .danger)
    }
}

@Suite("AmountDisplay")
struct AmountDisplayTests {
    private let nbsp = "\u{00A0}"

    @Test("Estimated amounts carry ≈ and secondary color")
    func estimated() {
        let d = AmountDisplay(value: 450_000, provenance: .estimated, signed: false, masked: false)
        #expect(d.text == "≈" + nbsp + "450,000" + nbsp + "₮")
        #expect(d.isSecondary)
        #expect(d.spokenText.hasPrefix("Ойролцоогоор"))
    }

    @Test("Confirmed and indicative amounts have no ≈ prefix", arguments: [AmountProvenance.confirmed, .indicative])
    func notEstimated(provenance: AmountProvenance) {
        let d = AmountDisplay(value: 450_000, provenance: provenance, signed: false, masked: false)
        #expect(d.text == "450,000" + nbsp + "₮")
        #expect(!d.isSecondary)
    }

    @Test("Three provenances never share a badge")
    func provenanceBadgesAreDistinct() {
        let labels = Set(AmountProvenance.allCases.map(\.badge.label))
        #expect(labels.count == AmountProvenance.allCases.count)
    }

    @Test("Masked amounts hide digits visually and for VoiceOver")
    func masked() {
        let d = AmountDisplay(value: 6_500_000, provenance: .confirmed, signed: false, masked: true)
        #expect(d.text.rangeOfCharacter(from: .decimalDigits) == nil)
        #expect(d.spokenText == AmountDisplay.spokenMasked)
    }

    @Test("Signed amounts use the transaction format")
    func signed() {
        let d = AmountDisplay(value: -450_000, provenance: nil, signed: true, masked: false)
        #expect(d.text == "\u{2212}450,000" + nbsp + "₮")
    }
}

@Suite("AsOfLabel")
struct AsOfLabelTests {
    @Test("Shows time only for today and date + time otherwise")
    func format() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 16, minute: 30))!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 9, minute: 5))!
        let earlier = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 9, minute: 5))!

        #expect(AsOfLabel.format(today, now: now, calendar: calendar) == "09:05")
        #expect(AsOfLabel.format(earlier, now: now, calendar: calendar) == "12-р сарын 5, 09:05")
    }

    @Test func sentenceAmountsRespectDiscreetMode() {
        #expect(MoneyFormat.amount(1_234_567, hidden: true) == MoneyFormat.masked)
        #expect(MoneyFormat.amount(1_234_567, hidden: false) == MoneyFormat.amount(1_234_567))
        #expect(MoneyFormat.spoken(1_234_567, hidden: true) == AmountDisplay.spokenMasked)
    }
}
