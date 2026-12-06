import Foundation
import Testing
@testable import SENDUP

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private let fixedNow = utc.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 10))!

// MARK: - Offer math

@Suite("OfferMath — Decimal offer arithmetic")
struct OfferMathTests {
    @Test("Annuity installment for 5,000,000 ₮ · 2.4% · 12 months")
    func annuityInstallment() {
        // 5,000,000 × 0.024 × 1.024¹² / (1.024¹² − 1) = 484,489.05… → 484,489
        #expect(OfferMath.annuityInstallment(principal: 5_000_000, monthlyRatePercent: 2.4, months: 12) == 484_489)
    }

    @Test("Zero rate splits principal evenly")
    func zeroRate() {
        #expect(OfferMath.annuityInstallment(principal: 1_200_000, monthlyRatePercent: 0, months: 12) == 100_000)
    }

    @Test("Schedule principal sums exactly to the loan; each amount = principal + interest")
    func scheduleConsistency() {
        let schedule = OfferMath.annuitySchedule(principal: 5_000_000, monthlyRatePercent: 2.4, months: 12,
                                                 firstDueDate: fixedNow, calendar: utc)
        #expect(schedule.count == 12)
        #expect(schedule.reduce(Decimal(0)) { $0 + $1.principal } == 5_000_000)
        #expect(schedule.allSatisfy { $0.amount == $0.principal + $0.interest })
        #expect(schedule.first?.interest == 120_000)
        // All but the last are the fixed installment; the last absorbs rounding.
        #expect(schedule.dropLast().allSatisfy { $0.amount == 484_489 })
        #expect(abs(((schedule.last?.amount ?? 0) - 484_489) as Decimal) <= 12)
        #expect(utc.dateComponents([.month], from: schedule[1].dueDate).month == 1)
    }

    @Test("Monthly compounding: 2.4% per month ≈ 32.92% per year")
    func compounded() {
        #expect(OfferMath.compoundedAnnualRatePercent(monthlyRatePercent: 2.4) == Decimal(string: "32.92"))
    }

    @Test("Effective rate without fees equals compounded nominal rate")
    func effectiveRateNoFees() {
        let schedule = OfferMath.annuitySchedule(principal: 5_000_000, monthlyRatePercent: 2.4, months: 12,
                                                 firstDueDate: fixedNow, calendar: utc)
        let apr = OfferMath.effectiveAnnualRatePercent(netAdvance: 5_000_000, installments: schedule.map(\.amount))
        let difference = abs((apr - Decimal(string: "32.92")!) as Decimal)
        #expect(difference < Decimal(string: "0.05")!)
    }

    @Test("Upfront fees raise the effective rate")
    func effectiveRateWithFees() {
        let schedule = OfferMath.annuitySchedule(principal: 5_000_000, monthlyRatePercent: 2.4, months: 12,
                                                 firstDueDate: fixedNow, calendar: utc)
        let noFee = OfferMath.effectiveAnnualRatePercent(netAdvance: 5_000_000, installments: schedule.map(\.amount))
        let withFee = OfferMath.effectiveAnnualRatePercent(netAdvance: 4_950_000, installments: schedule.map(\.amount))
        #expect(withFee > noFee)
        #expect(withFee > 34 && withFee < 36)
    }

    @Test("Degenerate inputs return 0")
    func effectiveRateDegenerate() {
        #expect(OfferMath.effectiveAnnualRatePercent(netAdvance: 0, installments: [100]) == 0)
        #expect(OfferMath.effectiveAnnualRatePercent(netAdvance: 100, installments: []) == 0)
        // Paying back less than received → no positive rate.
        #expect(OfferMath.effectiveAnnualRatePercent(netAdvance: 1_000, installments: [500, 400]) == 0)
    }

    @Test("Percent text uses a fixed '.' separator and up to 2 decimals")
    func percentText() {
        #expect(OfferMath.percentText(2.4) == "2.4%")
        #expect(OfferMath.percentText(Decimal(string: "35.126")!) == "35.13%")
        #expect(OfferMath.percentText(3) == "3%")
    }
}

@Suite("OfferCostSummary — total cost disclosure (FR-092)")
struct OfferCostSummaryTests {
    private func offer(fees: [OfferFee], schedule: [Installment]? = nil) -> LoanOffer {
        let base = MockOfferRepository.sampleOffer(now: fixedNow, expiresAt: nil, calendar: utc)
        return LoanOffer(id: base.id, version: base.version, applicationReference: base.applicationReference,
                         productName: base.productName, principal: base.principal, termMonths: base.termMonths,
                         monthlyRatePercent: base.monthlyRatePercent,
                         effectiveAnnualRatePercent: base.effectiveAnnualRatePercent,
                         repaymentMethod: base.repaymentMethod, fees: fees, schedule: schedule ?? base.schedule,
                         issuedAt: base.issuedAt, expiresAt: nil, materialTerms: base.materialTerms)
    }

    @Test("Sample offer: principal + interest, fee deducted at disbursement")
    func sampleOffer() {
        let offer = MockOfferRepository.sampleOffer(now: fixedNow, expiresAt: nil, calendar: utc)
        let cost = offer.cost
        let scheduled = offer.schedule.reduce(Decimal(0)) { $0 + $1.amount }
        #expect(cost.isConsistent)
        #expect(cost.totalFees == 50_000)
        #expect(cost.upfrontFees == 50_000)
        #expect(cost.netDisbursed == 4_950_000)
        #expect(cost.totalRepayable == scheduled)
        #expect(cost.totalRepayable == cost.principal + cost.totalInterest)
        #expect(cost.totalCost == cost.totalInterest + 50_000)
        #expect(cost.hasEqualInstallments == false || cost.largestInstallment - cost.smallestInstallment <= 1)
    }

    @Test("Fees added to repayment increase the total repayable, not the net amount")
    func addedFees() {
        let offer = offer(fees: [OfferFee(id: "f", name: "Fee", amount: 30_000, timing: .addedToRepayment)])
        let cost = offer.cost
        let scheduled = offer.schedule.reduce(Decimal(0)) { $0 + $1.amount }
        #expect(cost.totalRepayable == scheduled + 30_000)
        #expect(cost.netDisbursed == offer.principal)
        #expect(cost.upfrontFees == 0)
    }

    @Test("A schedule that doesn't add up to the principal is flagged")
    func inconsistent() {
        var schedule = MockOfferRepository.sampleOffer(now: fixedNow, expiresAt: nil, calendar: utc).schedule
        schedule.removeLast()
        #expect(offer(fees: [], schedule: schedule).cost.isConsistent == false)
        #expect(offer(fees: [], schedule: []).cost.isConsistent == false)
    }

    @Test("Mock APR comes from the effective-rate formula and includes the fee")
    func mockAPR() {
        let offer = MockOfferRepository.sampleOffer(now: fixedNow, expiresAt: nil, calendar: utc)
        #expect(offer.effectiveAnnualRatePercent > OfferMath.compoundedAnnualRatePercent(monthlyRatePercent: 2.4))
    }
}

// MARK: - Expiry

@Suite("OfferExpiry — countdown (FR-095, AC-05)")
struct OfferExpiryTests {
    private func text(_ seconds: TimeInterval) -> String {
        OfferExpiry.countdownText(expiresAt: fixedNow.addingTimeInterval(seconds), now: fixedNow)
    }

    @Test("Countdown text by range")
    func countdown() {
        #expect(text(47 * 3_600) == "1 өдөр 23 цаг үлдсэн")
        #expect(text(48 * 3_600) == "2 өдөр үлдсэн")
        #expect(text(5 * 3_600 + 4 * 60 + 30) == "5 цаг 4 минут үлдсэн")
        #expect(text(3 * 3_600) == "3 цаг үлдсэн")
        #expect(text(9 * 60 + 59) == "09:59 үлдсэн")
        #expect(text(1) == "00:01 үлдсэн")
        #expect(text(0) == "Хугацаа дууссан")
        #expect(text(-60) == "Хугацаа дууссан")
    }

    @Test("Spoken countdown has no ticking seconds")
    func spoken() {
        #expect(OfferExpiry.spokenCountdown(expiresAt: fixedNow.addingTimeInterval(9 * 60 + 1), now: fixedNow) == "10 минут үлдсэн")
        #expect(OfferExpiry.spokenCountdown(expiresAt: fixedNow.addingTimeInterval(20), now: fixedNow) == "1 минут үлдсэн")
    }

    @Test("Urgency: normal → soon in the last hour → expired")
    func urgency() {
        #expect(OfferExpiry.urgency(expiresAt: fixedNow.addingTimeInterval(3_601), now: fixedNow) == .normal)
        #expect(OfferExpiry.urgency(expiresAt: fixedNow.addingTimeInterval(3_600), now: fixedNow) == .soon)
        #expect(OfferExpiry.urgency(expiresAt: fixedNow, now: fixedNow) == .expired)
    }

    @Test("Acceptable only before expiry; no expiry = always acceptable")
    func acceptable() {
        #expect(OfferExpiry.isAcceptable(expiresAt: nil, now: fixedNow))
        #expect(OfferExpiry.isAcceptable(expiresAt: fixedNow.addingTimeInterval(1), now: fixedNow))
        #expect(!OfferExpiry.isAcceptable(expiresAt: fixedNow, now: fixedNow))
    }

    @Test("Deadline uses Mongolian month wording, not Roman numerals")
    func deadline() {
        let date = utc.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 9, minute: 5))!
        #expect(OfferExpiry.deadlineText(expiresAt: date, calendar: utc) == "12-р сарын 8, 09:05 хүртэл хүчинтэй")
    }
}

// MARK: - OTP

@Suite("OTP — code entry and resend timer")
struct OTPTests {
    @Test("Sanitize keeps ASCII digits only, up to the length")
    func sanitize() {
        #expect(OTPCode.sanitize("123 456") == "123456")
        #expect(OTPCode.sanitize("12-34-56-78") == "123456")
        #expect(OTPCode.sanitize("ab1c2") == "12")
        #expect(OTPCode.sanitize("١٢٣") == "")   // non-ASCII digits are rejected
        #expect(OTPCode.sanitize("9876", length: 4) == "9876")
    }

    @Test("Complete only at exact length with digits")
    func complete() {
        #expect(OTPCode.isComplete("123456"))
        #expect(!OTPCode.isComplete("12345"))
        #expect(!OTPCode.isComplete("12345a"))
        #expect(!OTPCode.isComplete("1234567"))
    }

    @Test("Invalid code message shows remaining attempts")
    func invalidMessage() {
        #expect(OTPCode.invalidMessage(attemptsRemaining: 2) == "Код буруу байна. 2 оролдлого үлдлээ.")
        #expect(OTPCode.invalidMessage(attemptsRemaining: 0) == "Код буруу байна.")
    }

    @Test("Resend timer counts down and unlocks")
    func resendTimer() {
        let timer = ResendTimer(availableAt: fixedNow.addingTimeInterval(60))
        #expect(timer.secondsRemaining(at: fixedNow) == 60)
        #expect(timer.label(at: fixedNow) == "Код дахин илгээх (1:00)")
        #expect(timer.label(at: fixedNow.addingTimeInterval(15.4)) == "Код дахин илгээх (0:45)")
        #expect(!timer.canResend(at: fixedNow.addingTimeInterval(59.5)))
        #expect(timer.canResend(at: fixedNow.addingTimeInterval(60)))
        #expect(timer.label(at: fixedNow.addingTimeInterval(90)) == "Код дахин илгээх")
        #expect(timer.secondsRemaining(at: fixedNow.addingTimeInterval(90)) == 0)
    }
}

// MARK: - Contract gate

@Suite("ContractSigningGate (FR-101, FR-102)")
struct ContractSigningGateTests {
    @Test("Must read and accept every required consent")
    func gate() {
        var gate = ContractSigningGate(required: ["a", "b"])
        #expect(!gate.canSign)
        #expect(gate.blockingReason == "Гэрээг эцэс хүртэл уншина уу.")

        gate.toggle("a")   // ignored before reading
        #expect(gate.accepted.isEmpty)

        gate.reachedEnd = true
        gate.toggle("a")
        #expect(!gate.canSign)
        #expect(gate.blockingReason == "Заавал тэмдэглэх зөвшөөрлүүдийг тэмдэглэнэ үү.")
        gate.toggle("b")
        #expect(gate.canSign)
        #expect(gate.blockingReason == nil)
        gate.toggle("b")
        #expect(!gate.canSign)
    }

    @Test("Explicit read confirmation is an alternative to scrolling")
    func explicitRead() {
        var gate = ContractSigningGate(required: ["a"])
        gate.confirmedRead = true
        gate.toggle("a")
        #expect(gate.canSign)
    }

    @Test("Optional (marketing) consent never blocks signing")
    func optionalConsent() {
        let contract = MockOfferRepository.sampleContract(for: MockOfferRepository.sampleOffer(expiresAt: nil))
        #expect(!contract.requiredConsentIDs.contains("marketing"))
        var gate = ContractSigningGate(reachedEnd: true, required: contract.requiredConsentIDs)
        for id in contract.requiredConsentIDs { gate.toggle(id) }
        #expect(gate.canSign)
    }
}

// MARK: - Disbursement status

@Suite("DisbursementStatus mapping (FR-110, AC-07)")
struct DisbursementStatusTests {
    @Test("Only `disbursed` is a confirmed success")
    func onlyDisbursedSucceeds() {
        for status in DisbursementStatus.allCases {
            #expect(status.isConfirmedSuccess == (status == .disbursed), "\(status)")
            #expect((status.badge.tone == .success) == (status == .disbursed), "\(status)")
        }
    }

    @Test("Terminal states stop polling")
    func terminal() {
        #expect(DisbursementStatus.disbursed.isTerminal)
        #expect(DisbursementStatus.failed.isTerminal)
        #expect(!DisbursementStatus.pending.isTerminal)
        #expect(!DisbursementStatus.processing.isTerminal)
        #expect(!DisbursementStatus.unknown.isTerminal)
    }

    @Test("Maps to application statuses (FR §9.1)")
    func applicationStatus() {
        #expect(DisbursementStatus.pending.applicationStatus == .disbursing)
        #expect(DisbursementStatus.processing.applicationStatus == .disbursing)
        #expect(DisbursementStatus.disbursed.applicationStatus == .disbursed)
        #expect(DisbursementStatus.failed.applicationStatus == .failed)
    }

    @Test("Failure message never claims money moved")
    func failureMessage() {
        #expect(DisbursementStatus.failed.message.contains("шилжээгүй"))
        #expect(!DisbursementStatus.unknown.message.contains("шилжлээ"))
    }

    @Test("Unknown backend values decode to .unknown")
    func decoding() throws {
        let decoded = try JSONDecoder().decode([DisbursementStatus].self, from: Data(#"["processing","on_hold"]"#.utf8))
        #expect(decoded == [.processing, .unknown])
    }

    @Test("Progress steps per status")
    func progress() {
        #expect(DisbursementProgress.steps(for: .pending).map(\.state) == [.current, .upcoming, .upcoming])
        #expect(DisbursementProgress.steps(for: .processing).map(\.state) == [.done, .current, .upcoming])
        #expect(DisbursementProgress.steps(for: .disbursed).map(\.state) == [.done, .done, .done])
        #expect(DisbursementProgress.steps(for: .failed).map(\.state) == [.done, .failed, .upcoming])
    }

    @Test("Account numbers are masked to the last four digits")
    func masking() {
        #expect(BankAccount.mask("5000123456784821") == "•••• 4821")
        #expect(BankAccount.mask("12") == "•••• 12")
        #expect(MockOfferRepository.accounts.allSatisfy { $0.maskedNumber.hasPrefix("•••• ") })
    }
}

// MARK: - Mock repository rules

@Suite("MockOfferRepository — business rules")
struct MockOfferRepositoryTests {
    @Test("Expired offer cannot be accepted (AC-05)")
    func expiredOffer() async throws {
        let repository = MockOfferRepository(scenario: .expired, latency: .zero)
        let offer = try await repository.loadOffer(applicationReference: "R")
        await #expect(throws: OfferFlowError.offerExpired) {
            _ = try await repository.acceptOffer(id: offer.id, version: offer.version)
        }
    }

    @Test("Accepting a stale version is refused (FR-098)")
    func staleVersion() async throws {
        let repository = MockOfferRepository(latency: .zero)
        let offer = try await repository.loadOffer(applicationReference: "R")
        await #expect(throws: OfferFlowError.offerChanged) {
            _ = try await repository.acceptOffer(id: offer.id, version: offer.version - 1)
        }
    }

    @Test("Three wrong codes lock signing")
    func otpLock() async throws {
        let repository = MockOfferRepository(latency: .zero, stage: .contract)
        let challenge = try await repository.requestSigningCode(contractID: "contract-7731")
        #expect(try await repository.verifySignature(contractID: "contract-7731", challengeID: challenge.id, code: "000000")
                == .invalidCode(attemptsRemaining: 2))
        #expect(try await repository.verifySignature(contractID: "contract-7731", challengeID: challenge.id, code: "000000")
                == .invalidCode(attemptsRemaining: 1))
        #expect(try await repository.verifySignature(contractID: "contract-7731", challengeID: challenge.id, code: "000000")
                == .locked)
        #expect(try await repository.verifySignature(contractID: "contract-7731", challengeID: challenge.id,
                                                     code: MockOfferRepository.validCode) == .locked)
    }

    @Test("No disbursement without a signed contract (AC-06)")
    func requiresSignature() async {
        let repository = MockOfferRepository(latency: .zero, stage: .contract)
        await #expect(throws: RepositoryError.self) {
            _ = try await repository.startDisbursement(contractID: "contract-7731", accountID: "acc-khan",
                                                       idempotencyKey: "k1")
        }
    }

    @Test("Same idempotency key never creates a second disbursement (FR-113)")
    func idempotency() async throws {
        let repository = MockOfferRepository(latency: .zero, stage: .disbursement)
        async let first = repository.startDisbursement(contractID: "contract-7731", accountID: "acc-khan", idempotencyKey: "k1")
        async let second = repository.startDisbursement(contractID: "contract-7731", accountID: "acc-khan", idempotencyKey: "k1")
        let (a, b) = try await (first, second)
        #expect(a.id == b.id)
        let other = try await repository.startDisbursement(contractID: "contract-7731", accountID: "acc-khan", idempotencyKey: "k2")
        #expect(other.id != a.id)
    }

    @Test("Unverified accounts are refused (FR-108)")
    func unverifiedAccount() async {
        let repository = MockOfferRepository(latency: .zero, stage: .disbursement)
        await #expect(throws: RepositoryError.self) {
            _ = try await repository.startDisbursement(contractID: "contract-7731", accountID: "acc-tdb", idempotencyKey: "k")
        }
    }
}

// MARK: - View models

@MainActor
@Suite("Offer flow view models")
struct OfferFlowViewModelTests {
    @Test("Offer: loads, accepts the shown version, and reuses the acceptance")
    func acceptOffer() async throws {
        let vm = OfferViewModel(repository: MockOfferRepository(latency: .zero), applicationReference: "R")
        await vm.load()
        let offer = try #require(vm.offer)
        #expect(vm.canAccept(now: .now))
        let acceptance = try #require(await vm.accept())
        #expect(acceptance.offerVersion == offer.version)
        #expect(await vm.accept() == acceptance)
    }

    @Test("Offer: expired offer is blocked locally without calling the backend")
    func expiredLocally() async {
        let vm = OfferViewModel(repository: MockOfferRepository(scenario: .expired, latency: .zero), applicationReference: "R")
        await vm.load()
        #expect(!vm.canAccept(now: .now))
        #expect(await vm.accept() == nil)
        #expect(vm.actionFailure == .expired)
    }

    @Test("Offer: load failure exposes the support reference")
    func loadFailure() async {
        let vm = OfferViewModel(repository: MockOfferRepository(scenario: .loadFailure, latency: .zero), applicationReference: "R")
        await vm.load()
        guard case .failed(let error) = vm.phase else { Issue.record("expected failure"); return }
        #expect(!error.reference.isEmpty)
    }

    @Test("Offer: decline moves to the declined result")
    func decline() async {
        let vm = OfferViewModel(repository: MockOfferRepository(latency: .zero), applicationReference: "R")
        await vm.load()
        await vm.decline()
        #expect(vm.phase == .declined)
    }

    private func readyContract(_ scenario: OfferMockScenario = .standard) async -> ContractViewModel {
        let vm = ContractViewModel(repository: MockOfferRepository(scenario: scenario, latency: .zero, stage: .contract),
                                   contractID: "contract-7731")
        await vm.load()
        vm.markReachedEnd()
        for id in vm.contract?.requiredConsentIDs ?? [] { vm.toggleConsent(id) }
        return vm
    }

    @Test("Contract: cannot start signing before the gate opens")
    func gateBlocksSigning() async {
        let vm = ContractViewModel(repository: MockOfferRepository(latency: .zero, stage: .contract),
                                   contractID: "contract-7731")
        await vm.load()
        await vm.beginSigning()
        #expect(vm.step == .idle)
    }

    @Test("Contract: wrong code shows attempts, correct code signs")
    func signing() async {
        let vm = await readyContract()
        await vm.beginSigning()
        #expect(vm.step == .entering)
        vm.updateCode("111111")
        await vm.submitCode()
        #expect(vm.step == .entering)
        #expect(vm.codeError == OTPCode.invalidMessage(attemptsRemaining: 2))
        #expect(vm.code.isEmpty)
        vm.updateCode("12 34 56")
        #expect(vm.code == "123456")
        await vm.submitCode()
        #expect(vm.signedContract?.number == "ЗГ-2026/0812")
    }

    @Test("Contract: a server failure signs nothing and allows a safe retry (FR-105, AC-06)")
    func signingFailure() async {
        let vm = await readyContract(.signingFailure)
        await vm.beginSigning()
        vm.updateCode(MockOfferRepository.validCode)
        await vm.submitCode()
        guard case .failed(.server) = vm.step else { Issue.record("expected server failure, got \(vm.step)"); return }
        #expect(vm.signedContract == nil)
        await vm.beginSigning()
        vm.updateCode(MockOfferRepository.validCode)
        await vm.submitCode()
        #expect(vm.signedContract != nil)
    }

    @Test("Disbursement: tracks pending → processing → disbursed")
    func disbursementSuccess() async {
        let vm = DisbursementViewModel(repository: MockOfferRepository(latency: .zero, stage: .disbursement),
                                       contractID: "contract-7731", amount: 4_950_000, pollInterval: .zero)
        await vm.loadAccounts()
        #expect(vm.selectedAccount == nil)   // two eligible accounts → customer chooses
        await vm.confirm()
        #expect(vm.disbursement == nil)      // nothing selected, nothing sent
        vm.select(MockOfferRepository.accounts[2])   // unverified → ignored
        #expect(vm.selectedAccount == nil)
        vm.select(MockOfferRepository.accounts[0])
        await vm.confirm()
        #expect(vm.disbursement?.status == .pending)
        await vm.track()
        #expect(vm.disbursement?.status == .disbursed)
        #expect(vm.disbursement?.completedAt != nil)
    }

    @Test("Disbursement: confirmed failure → retry uses a new idempotency key and succeeds")
    func disbursementRetry() async {
        let counter = KeyCounter()
        let vm = DisbursementViewModel(repository: MockOfferRepository(scenario: .disbursementFailure, latency: .zero,
                                                                       stage: .disbursement),
                                       contractID: "contract-7731", amount: 4_950_000, pollInterval: .zero,
                                       makeKey: { counter.next() })
        await vm.loadAccounts()
        vm.select(MockOfferRepository.accounts[0])
        let firstKey = vm.idempotencyKey
        await vm.confirm()
        await vm.track()
        #expect(vm.disbursement?.status == .failed)
        #expect(vm.disbursement?.isConfirmedSuccessLike == false)
        await vm.retryAfterFailure()
        #expect(vm.idempotencyKey != firstKey)
        await vm.track()
        #expect(vm.disbursement?.status == .disbursed)
    }
}

private extension Disbursement {
    var isConfirmedSuccessLike: Bool { status.isConfirmedSuccess || completedAt != nil }
}

private final class KeyCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> String {
        lock.lock(); defer { lock.unlock() }
        value += 1
        return "key-\(value)"
    }
}
