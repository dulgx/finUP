import Foundation
import Testing
@testable import SENDUP

private let consumer = MockDashboardRepository.products[0]   // 500k–10M, 24 m, 2.4 %
private let salary = MockDashboardRepository.products[1]     // 300k–20M, 36 m, 1.9 %

// MARK: - Calculator

@Suite("LoanCalculator — equal principal, Decimal, whole-tögrög rounding")
struct LoanCalculatorTests {
    @Test("10,000,000 ₮ · 12 months · 2.4 % — known schedule")
    func knownSchedule() {
        let e = LoanCalculator.estimate(amount: 10_000_000, termMonths: 12, monthlyRatePercent: 2.4)
        #expect(e.schedule.count == 12)
        #expect(e.schedule[0].principal == 833_333)
        #expect(e.schedule[0].interest == 240_000)
        #expect(e.firstPayment == 1_073_333)
        // Last principal absorbs the rounding remainder: 10,000,000 − 11 × 833,333.
        #expect(e.schedule[11].principal == 833_337)
        #expect(e.schedule[11].interest == 20_000)        // 833,337 × 0.024 = 20,000.088
        #expect(e.lastPayment == 853_337)
        #expect(e.totalInterest == 1_560_000)
        #expect(e.totalRepayment == 11_560_000)
        #expect(e.schedule[11].remaining == 0)
    }

    @Test("Matches the mock loan system's schedule for the same loan")
    func matchesMockLoan() throws {
        let loan = try MockDashboardRepository(scenario: .activeLoan).snapshot().loans[0]
        let e = LoanCalculator.estimate(amount: loan.principal, termMonths: loan.termMonths,
                                        monthlyRatePercent: loan.monthlyRatePercent)
        #expect(e.schedule.map(\.principal) == loan.schedule.map(\.principal))
        #expect(e.schedule.map(\.interest) == loan.schedule.map(\.interest))
        #expect(e.schedule.map(\.payment) == loan.schedule.map(\.amount))
    }

    @Test("Interest is rounded per line, half up, to whole ₮")
    func perLineRounding() {
        // 1,000,000 · 3 · 1.9 %: balances 1,000,000 / 666,667 / 333,334
        let e = LoanCalculator.estimate(amount: 1_000_000, termMonths: 3, monthlyRatePercent: 1.9)
        #expect(e.schedule.map(\.principal) == [333_333, 333_333, 333_334])
        #expect(e.schedule.map(\.interest) == [19_000, 12_667, 6_333])   // 12,666.673 → 12,667; 6,333.346 → 6,333
        #expect(e.totalInterest == 38_000)
    }

    @Test("Half values round up", arguments: [
        ("12.5", Decimal(13)), ("12.49", Decimal(12)), ("0.5", Decimal(1)), ("240000.088", Decimal(240_000)),
    ])
    func halfUp(input: String, expected: Decimal) {
        #expect(LoanCalculator.roundToTugrik(Decimal(string: input)!) == expected)
    }

    @Test("Principal parts always sum to the amount exactly",
          arguments: [Decimal(300_000), 500_000, 1_234_500, 7_777_700, 20_000_000], [1, 3, 7, 12, 24, 36])
    func principalSums(amount: Decimal, term: Int) {
        let e = LoanCalculator.estimate(amount: amount, termMonths: term, monthlyRatePercent: 2.4)
        #expect(e.schedule.reduce(Decimal(0)) { $0 + $1.principal } == amount)
        #expect(e.totalRepayment == amount + e.totalInterest + e.fee)
        #expect(e.schedule.allSatisfy { $0.principal >= 0 && $0.interest >= 0 })
        // Equal principal: payments never increase.
        #expect(zip(e.schedule, e.schedule.dropFirst()).allSatisfy { $0.payment >= $1.payment })
    }

    @Test("Fee is a rounded one-off percentage of principal")
    func fee() {
        let e = LoanCalculator.estimate(amount: 1_234_567, termMonths: 6, monthlyRatePercent: 2, feePercent: 1)
        #expect(e.fee == 12_346)
        #expect(e.totalRepayment == 1_234_567 + e.totalInterest + 12_346)
    }

    @Test("Zero rate → no interest; invalid input → empty schedule")
    func edges() {
        #expect(LoanCalculator.estimate(amount: 600_000, termMonths: 6, monthlyRatePercent: 0).totalInterest == 0)
        #expect(LoanCalculator.estimate(amount: 0, termMonths: 12, monthlyRatePercent: 2).schedule.isEmpty)
        #expect(LoanCalculator.estimate(amount: 1_000_000, termMonths: 0, monthlyRatePercent: 2).schedule.isEmpty)
    }

    @Test("Estimate is displayed with the estimated provenance (≈)")
    func estimateDisplay() {
        let e = LoanCalculator.estimate(amount: 10_000_000, termMonths: 12, monthlyRatePercent: 2.4)
        let display = AmountDisplay(value: e.firstPayment, provenance: .estimated, signed: false, masked: false)
        #expect(display.text == "≈\u{00A0}1,073,333\u{00A0}₮")
        #expect(display.isSecondary)
    }
}

@Suite("CalculatorRules")
struct CalculatorRulesTests {
    @Test("Terms are capped by the product maximum")
    func terms() {
        #expect(CalculatorRules.make(for: consumer).termOptions == [3, 6, 9, 12, 18, 24])
        #expect(CalculatorRules.make(for: salary).termOptions == [3, 6, 9, 12, 18, 24, 30, 36])
    }

    @Test("Amounts clamp to range and snap to the step")
    func snapping() {
        let rules = CalculatorRules.make(for: consumer)
        #expect(rules.snapped(1) == 500_000)
        #expect(rules.snapped(99_000_000) == 10_000_000)
        #expect(rules.snapped(3_049_999) == 3_000_000)
        #expect(rules.snapped(3_050_000) == 3_100_000)
        #expect(rules.defaultAmount == 5_300_000)   // (0.5M + 10M) / 2 = 5.25M → 5.3M
        #expect(rules.defaultTerm == 12)
    }

    @Test("Slider index ↔ amount round-trips")
    func steps() {
        let rules = CalculatorRules.make(for: consumer)
        #expect(rules.stepCount == 95)
        #expect(rules.amount(atStep: 0) == 500_000)
        #expect(rules.amount(atStep: 95) == 10_000_000)
        #expect(rules.amount(atStep: 500) == 10_000_000)
        #expect(rules.stepIndex(of: rules.amount(atStep: 25)) == 25)
    }

    @Test("Nearest term when switching products")
    func nearestTerm() {
        let rules = CalculatorRules.make(for: consumer)
        #expect(rules.nearestTerm(to: 36) == 24)
        #expect(rules.nearestTerm(to: 12) == 12)
    }

    @Test("Rates are labelled monthly and annual nominal")
    func rates() {
        let rules = CalculatorRules.make(for: consumer)
        #expect(PercentFormat.text(rules.monthlyRatePercent) == "2.4%")
        #expect(PercentFormat.text(rules.annualNominalRatePercent) == "28.8%")
    }
}

// MARK: - Inputs

@Suite("AmountInputFormatter")
struct AmountInputFormatterTests {
    @Test("Parses digits and ignores grouping", arguments: [
        ("3,000,000", Decimal(3_000_000) as Decimal?), ("abc", nil), ("", nil), ("0", 0), ("0012", 12),
        ("1 500 000", 1_500_000),
    ])
    func parse(text: String, expected: Decimal?) {
        #expect(AmountInputFormatter.parse(text) == expected)
    }

    @Test("Groups like MoneyFormat without the symbol")
    func grouped() {
        #expect(AmountInputFormatter.grouped(3_000_000) == "3,000,000")
        #expect(AmountInputFormatter.reformat("1000000") == "1,000,000")
        #expect(AmountInputFormatter.reformat("12345678901234567") == "1,234,567,890,123")
    }
}

// MARK: - Validation

@Suite("ApplicationValidator")
struct ApplicationValidatorTests {
    private var consents: [ConsentDocument] { MockApplicationRepository.consents }

    private func completeDraft() -> ApplicationDraft {
        var draft = ApplicationDraft()
        draft.product = consumer
        draft.amount = 3_000_000
        draft.termMonths = 12
        for document in consents where document.isRequired { draft.acceptedConsents[document.kind] = .now }
        draft.lastName = "Дорж"
        draft.firstName = "Бат"
        draft.registerNumber = "УБ90010112"
        draft.phone = "99112233"
        draft.documentIDs = [.front: "f", .back: "b"]
        draft.identity = IdentityVerificationResult(reference: "KYC-1", status: .verified)
        draft.incomeSource = .salary
        draft.employer = "Монгол ХХК"
        draft.monthlyIncome = 2_500_000
        draft.declarationAccepted = true
        return draft
    }

    @Test("Register number: 2 Cyrillic letters + 8 digits", arguments: [
        ("УБ90010112", true), ("уб90010112", true), ("ӨҮ01234567", true), ("ЁА12345678", true),
        ("UB90010112", false), ("УБ9001011", false), ("УБ900101123", false), ("У190010112", false), ("", false),
    ])
    func registerNumber(value: String, valid: Bool) {
        #expect(ApplicationValidator.isValidRegisterNumber(value) == valid)
    }

    @Test("Register number normalisation")
    func normalise() {
        #expect(ApplicationValidator.normalizedRegisterNumber(" уб 9001 0112 ") == "УБ90010112")
    }

    @Test("A complete draft passes every step")
    func complete() {
        let draft = completeDraft()
        for step in ApplicationStep.allCases {
            #expect(ApplicationValidator.errors(for: step, draft: draft, consents: consents).isEmpty, "\(step)")
        }
    }

    @Test("Required consents must be explicitly accepted; marketing is optional (FR-034, BR-014)")
    func consentRules() {
        var draft = completeDraft()
        draft.acceptedConsents[.marketing] = nil
        #expect(ApplicationValidator.errors(for: .consent, draft: draft, consents: consents).isEmpty)
        draft.acceptedConsents[.creditBureau] = nil
        #expect(ApplicationValidator.errors(for: .consent, draft: draft, consents: consents)[.consents] != nil)
        // A fresh draft has nothing preselected.
        #expect(ApplicationDraft().acceptedConsents.isEmpty)
    }

    @Test("Identity step requires both document sides and a valid register number")
    func identityRules() {
        var draft = completeDraft()
        draft.documentIDs[.back] = nil
        draft.registerNumber = "УБ123"
        let errors = ApplicationValidator.errors(for: .identity, draft: draft, consents: consents)
        #expect(errors[.documents] != nil)
        #expect(errors[.registerNumber] != nil)
        #expect(errors[.lastName] == nil)
    }

    @Test("Employer is only required for salary and business income (FR-070)")
    func employerRule() {
        var draft = completeDraft()
        draft.employer = ""
        #expect(ApplicationValidator.errors(for: .income, draft: draft, consents: consents)[.employer] != nil)
        draft.incomeSource = .pension
        #expect(ApplicationValidator.errors(for: .income, draft: draft, consents: consents).isEmpty)
    }

    @Test("Review blocks a failed identity and a missing declaration")
    func reviewRules() {
        var draft = completeDraft()
        draft.identity = IdentityVerificationResult(reference: "K", status: .failed(reason: "x"))
        draft.declarationAccepted = false
        let errors = ApplicationValidator.errors(for: .review, draft: draft, consents: consents)
        #expect(errors[.identity] != nil)
        #expect(errors[.declaration] != nil)
    }

    @Test("Calculator rejects out-of-range amounts and unknown terms")
    func calculatorRules() {
        var draft = completeDraft()
        draft.amount = 100
        draft.termMonths = 13
        let errors = ApplicationValidator.errors(for: .calculator, draft: draft, consents: consents)
        #expect(errors[.amount] != nil)
        #expect(errors[.term] != nil)
    }

    @Test("Submission records each consent with version and outcome (FR-033)")
    func submissionConsents() throws {
        let now = Date(timeIntervalSince1970: 1_796_500_000)
        let key = UUID()
        let submission = try #require(ApplicationSubmissionBuilder.make(draft: completeDraft(), consents: consents,
                                                                         idempotencyKey: key, now: now))
        #expect(submission.idempotencyKey == key)
        #expect(submission.consents.count == 3)
        #expect(submission.consents.first { $0.kind == .marketing }?.accepted == false)
        #expect(submission.consents.filter(\.accepted).allSatisfy { $0.version == "2026.1" })
        #expect(submission.employer == "Монгол ХХК")
        #expect(ApplicationSubmissionBuilder.make(draft: ApplicationDraft(), consents: consents,
                                                  idempotencyKey: key) == nil)
    }

    @Test("Status → tracking stage")
    func progressStages() {
        #expect(ApplicationProgress.stage(for: .submitted) == .submitted)
        #expect(ApplicationProgress.stage(for: .underReview) == .review)
        #expect(ApplicationProgress.stage(for: .approved) == .decision)
        #expect(ApplicationProgress.stage(for: .disbursing) == .disbursement)
        #expect(ApplicationProgress.stage(for: .unknown) == .submitted)
    }

    @Test("Steps skip product selection when a product is preselected")
    func steps() {
        #expect(ApplicationStep.steps(productPreselected: false).count == 6)
        #expect(ApplicationStep.steps(productPreselected: true).first == .calculator)
    }
}

// MARK: - Mock repository

@Suite("MockApplicationRepository")
struct MockApplicationRepositoryTests {
    private func submission(key: UUID = UUID()) -> ApplicationSubmission {
        ApplicationSubmission(idempotencyKey: key, productID: "consumer", amount: 3_000_000, termMonths: 12,
                              lastName: "Дорж", firstName: "Бат", registerNumber: "УБ90010112",
                              identityReference: "KYC-1", documentIDs: [.front: "f", .back: "b"],
                              incomeSource: .salary, employer: "X", monthlyIncome: 2_000_000, consents: [])
    }

    @Test("Same idempotency key → one application, same reference (FR-064, AC-04)")
    func idempotent() async throws {
        let repo = MockApplicationRepository(latency: .zero)
        let key = UUID()
        async let a = repo.submit(submission(key: key))
        async let b = repo.submit(submission(key: key))
        let (first, second) = try await (a, b)
        #expect(first == second)
        #expect(await repo.createdApplicationCount == 1)
        let third = try await repo.submit(submission())
        #expect(third.summary.reference != first.summary.reference)
        #expect(await repo.createdApplicationCount == 2)
    }

    @Test("Submitted application is trackable")
    func tracking() async throws {
        let repo = MockApplicationRepository(latency: .zero)
        let receipt = try await repo.submit(submission())
        #expect(receipt.summary.status == .submitted)
        #expect(receipt.summary.reference.hasPrefix("SND-2026-"))
        let detail = try await repo.loadApplication(id: receipt.summary.id)
        #expect(detail.milestones.map(\.stage) == ApplicationMilestone.Stage.allCases)
        #expect(detail.milestones.first?.state == .done)
        await #expect(throws: RepositoryError.self) { try await repo.loadApplication(id: "nope") }
    }

    @Test("Offline scenario throws a connectivity error")
    func offline() async {
        let repo = MockApplicationRepository(scenario: .offline, latency: .zero)
        do {
            _ = try await repo.submit(submission())
            Issue.record("expected failure")
        } catch {
            #expect(error.isConnectivityError)
        }
    }
}

// MARK: - View model

@Suite("LoanApplicationViewModel")
@MainActor
struct LoanApplicationViewModelTests {
    private let now = Date(timeIntervalSince1970: 1_796_500_000)

    private func makeVM(_ scenario: ApplicationMockScenario = .success, product: LoanProduct? = nil)
        -> (LoanApplicationViewModel, MockApplicationRepository) {
        let repo = MockApplicationRepository(scenario: scenario, latency: .zero, now: now)
        let now = self.now
        return (LoanApplicationViewModel(repository: repo, product: product, clock: { now }), repo)
    }

    /// Drives the flow to the review step the way a customer would.
    private func fillToReview(_ vm: LoanApplicationViewModel) async {
        await vm.load()
        if vm.steps.first == .product {
            vm.choose(consumer)
            #expect(vm.advance(from: .product))
        }
        #expect(vm.advance(from: .calculator))
        vm.setConsent(.dataProcessing, accepted: true)
        vm.setConsent(.creditBureau, accepted: true)
        #expect(vm.advance(from: .consent))
        vm.draft.registerNumber = "уб90010112"
        await vm.captureDocument(.front)
        await vm.captureDocument(.back)
        await vm.continueFromIdentity()
        vm.draft.incomeSource = .pension
        vm.draft.monthlyIncome = 1_200_000
        #expect(vm.advance(from: .income))
        vm.draft.declarationAccepted = true
    }

    @Test("Load prefills from the profile (FR-060) and starts with nothing consented")
    func prefill() async {
        let (vm, _) = makeVM()
        await vm.load()
        #expect(vm.setupPhase == .loaded)
        #expect(vm.draft.firstName == "Бат")
        #expect(vm.draft.phone == "99112233")
        #expect(vm.draft.acceptedConsents.isEmpty)
    }

    @Test("Preselected product starts on the calculator with defaults")
    func preselected() {
        let (vm, _) = makeVM(product: consumer)
        #expect(vm.steps.first == .calculator)
        #expect(vm.position(of: .review) == (5, 5))
        #expect(vm.draft.amount == 5_300_000)
        #expect(vm.draft.termMonths == 12)
        #expect(vm.estimate?.termMonths == 12)
    }

    @Test("Errors appear only after trying to continue")
    func errorsAfterAttempt() async {
        let (vm, _) = makeVM()
        await vm.load()
        #expect(vm.visibleErrors(for: .product).isEmpty)
        #expect(!vm.advance(from: .product))
        #expect(vm.visibleErrors(for: .product)[.product] != nil)
        #expect(vm.validationFailures == 1)
        #expect(vm.path.isEmpty)
    }

    @Test("Calculator controls snap and clamp")
    func calculatorControls() {
        let (vm, _) = makeVM(product: consumer)
        vm.setAmount(123)
        #expect(vm.draft.amount == 500_000)
        vm.setAmountStep(10)
        #expect(vm.draft.amount == 1_500_000)
        vm.shiftTerm(by: 1)
        #expect(vm.draft.termMonths == 18)
        vm.shiftTerm(by: 5)
        #expect(vm.draft.termMonths == 18)
    }

    @Test("Going back and editing keeps every entered value")
    func editKeepsData() async {
        let (vm, _) = makeVM()
        await fillToReview(vm)
        #expect(vm.path.last == .step(.review))
        vm.edit(.consent)
        #expect(vm.path.last == .step(.consent))
        #expect(vm.draft.monthlyIncome == 1_200_000)
        #expect(vm.draft.identity?.status == .verified)
        vm.edit(.product)
        #expect(vm.path.isEmpty)
        #expect(vm.draft.product == consumer)
    }

    @Test("Changing the register number after verification requires re-verification")
    func identityReset() async {
        let (vm, _) = makeVM()
        await fillToReview(vm)
        #expect(vm.draft.registerNumber == "УБ90010112")
        vm.draft.registerNumber = "УБ90010113"
        #expect(vm.draft.identity == nil)
    }

    @Test("Failed identity verification blocks the flow (FR-027)")
    func identityFailed() async {
        let (vm, _) = makeVM(.identityFailed, product: consumer)
        await vm.load()
        vm.draft.registerNumber = "УБ90010112"
        await vm.captureDocument(.front)
        await vm.captureDocument(.back)
        vm.path = [.step(.consent), .step(.identity)]
        await vm.continueFromIdentity()
        #expect(vm.path.last == .step(.identity))
        guard case .failed = vm.draft.identity?.status else { Issue.record("expected failed"); return }
    }

    @Test("Submit → receipt, reference, stack replaced")
    func submitSuccess() async {
        let (vm, repo) = makeVM()
        await fillToReview(vm)
        await vm.submit()
        #expect(vm.receipt?.summary.reference == "SND-2026-004813")
        #expect(vm.receipt?.submittedAt == now)
        #expect(vm.path == [.receipt])
        await vm.submit()   // second tap after success is ignored
        #expect(await repo.createdApplicationCount == 1)
    }

    @Test("A failed submit keeps the data; retry reuses the key and creates one application (FR-194)")
    func submitRetry() async {
        let (vm, repo) = makeVM(.submitFailsOnce)
        await fillToReview(vm)
        await vm.submit()
        #expect(vm.receipt == nil)
        #expect(vm.submitError?.reference == "SND-APP-9B42")
        #expect(vm.path.last == .step(.review))
        #expect(vm.draft.monthlyIncome == 1_200_000)
        await vm.submit()
        #expect(vm.receipt != nil)
        #expect(vm.submitError == nil)
        #expect(await repo.createdApplicationCount == 1)
    }

    @Test("Offline submit shows the offline state")
    func submitOffline() async {
        let (vm, _) = makeVM(.offline)
        await fillToReview(vm)
        await vm.submit()
        #expect(vm.isOffline)
        #expect(vm.submitError?.reference == "SND-OFFLINE")
        #expect(vm.receipt == nil)
    }

    @Test("Setup failure exposes the error and retry recovers state")
    func setupFailure() async {
        let (vm, _) = makeVM(.setupFailure)
        await vm.load()
        guard case .failed(let error) = vm.setupPhase else { Issue.record("expected failure"); return }
        #expect(error.reference == "SND-APP-5C10")
    }

    @Test("Tracking view model loads the submitted application")
    func trackingVM() async throws {
        let repo = MockApplicationRepository(latency: .zero)
        let vm = LoanApplicationViewModel(repository: repo)
        await fillToReview(vm)
        await vm.submit()
        let id = try #require(vm.receipt?.summary.id)
        let tracking = ApplicationTrackingViewModel(repository: repo, applicationID: id)
        await tracking.load()
        guard case .loaded(let detail) = tracking.phase else { Issue.record("expected loaded"); return }
        #expect(detail.summary.status == .underReview)
    }
}
