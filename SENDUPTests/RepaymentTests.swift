import Foundation
import Testing
@testable import SENDUP

// Phase 06 — repayment and transaction history.

private let fixedNow = Date(timeIntervalSince1970: 1_796_500_000)

private func loan(_ scenario: MockScenario = .activeLoan) throws -> Loan {
    try MockDashboardRepository(scenario: scenario, now: fixedNow).snapshot().loans[0]
}

private func options(customRange: ClosedRange<Decimal>? = 10_000...5_000_000,
                     overdue: Decimal? = nil,
                     next: Installment? = nil,
                     settlement: Bool = true) -> RepaymentOptions {
    RepaymentOptions(loanId: "loan-1", nextInstallment: next, overdueAmount: overdue, customRange: customRange,
                     allowsEarlySettlement: settlement, merchantName: "M", allocationNote: "",
                     methods: MockPaymentRepository.methods, asOf: fixedNow)
}

private func intent(_ status: PaymentStatus, action: PaymentNextAction? = nil) -> PaymentIntent {
    PaymentIntent(id: "pi", reference: "R", idempotencyKey: "k", loanId: "loan-1", loanContractNumber: "C",
                  purpose: .nextInstallment, amount: 100_000, fee: 0, methodKind: .bankApp, methodTitle: "QPay",
                  status: status, nextAction: action, statusMessage: nil, createdAt: fixedNow, updatedAt: fixedNow)
}

// MARK: - Amount validation

@Suite("Repayment amount validation (FR-144)")
struct AmountValidationTests {
    private let range: ClosedRange<Decimal> = 10_000...5_000_000

    @Test("Parses grouped input, spaces, and the currency sign")
    func parsing() {
        #expect(RepaymentAmountValidator.parse("1,250,000") == 1_250_000)
        #expect(RepaymentAmountValidator.parse("1 250 000 ₮") == 1_250_000)
        #expect(RepaymentAmountValidator.parse("1\u{00A0}250\u{00A0}000") == 1_250_000)
        #expect(RepaymentAmountValidator.parse("12.5") == nil)
        #expect(RepaymentAmountValidator.parse("-500") == nil)
        #expect(RepaymentAmountValidator.parse("abc") == nil)
        #expect(RepaymentAmountValidator.parse("١٢٣") == nil, "Non-ASCII digits are rejected")
        #expect(RepaymentAmountValidator.parse("") == nil)
    }

    @Test("Bounds are inclusive")
    func bounds() {
        #expect(RepaymentAmountValidator.validate("10,000", range: range) == .success(10_000))
        #expect(RepaymentAmountValidator.validate("5,000,000", range: range) == .success(5_000_000))
        #expect(RepaymentAmountValidator.validate("9,999", range: range) == .failure(.belowMinimum(10_000)))
        #expect(RepaymentAmountValidator.validate("5,000,001", range: range) == .failure(.aboveMaximum(5_000_000)))
    }

    @Test("Empty and malformed input")
    func malformed() {
        #expect(RepaymentAmountValidator.validate("", range: range) == .failure(.empty))
        #expect(RepaymentAmountValidator.validate("   ", range: range) == .failure(.empty))
        #expect(RepaymentAmountValidator.validate("10.000,5", range: range) == .failure(.invalid))
        #expect(RepaymentAmountValidator.validate("0", range: range) == .failure(.belowMinimum(10_000)))
    }

    @Test("Live input grouping")
    func formatting() {
        #expect(RepaymentAmountValidator.formatInput("1250000") == "1,250,000")
        #expect(RepaymentAmountValidator.formatInput("1,25") == "125")
        #expect(RepaymentAmountValidator.formatInput("12a") == "12a", "Unparseable input is left for validation")
    }

    @Test("Error messages honor discreet mode")
    func maskedMessages() {
        let error = AmountValidationError.aboveMaximum(5_000_000)
        #expect(error.message(hidden: false).contains("5,000,000"))
        #expect(!error.message(hidden: true).contains("5,000,000"))
        #expect(error.message(hidden: true).contains(MoneyFormat.masked))
    }
}

// MARK: - Amount choice

@Suite("Repayment amount choice (FR-134, FR-146)")
struct AmountResolverTests {
    @Test("Overdue is offered first when present")
    func purposeOrder() throws {
        let next = try loan().nextInstallment
        let opts = options(overdue: 1_200_000, next: next)
        #expect(RepaymentAmountResolver.purposes(for: opts) == [.overdue, .nextInstallment, .custom, .fullSettlement])
        #expect(RepaymentAmountResolver.defaultPurpose(for: opts) == .overdue)
        #expect(RepaymentAmountResolver.purposes(for: options(customRange: nil, settlement: false)).isEmpty)
    }

    @Test("Server amounts are used as-is")
    func serverAmounts() throws {
        let next = try #require(try loan().nextInstallment)
        let opts = options(overdue: 1_200_000, next: next)
        #expect(RepaymentAmountResolver.resolve(.overdue, options: opts, customInput: "", quote: nil, now: fixedNow)
                == .ready(1_200_000))
        #expect(RepaymentAmountResolver.resolve(.nextInstallment, options: opts, customInput: "", quote: nil, now: fixedNow)
                == .ready(next.amount))
    }

    @Test("Custom amount goes through validation")
    func custom() {
        let opts = options()
        #expect(RepaymentAmountResolver.resolve(.custom, options: opts, customInput: "50,000", quote: nil, now: fixedNow)
                == .ready(50_000))
        #expect(RepaymentAmountResolver.resolve(.custom, options: opts, customInput: "5", quote: nil, now: fixedNow)
                == .invalid(.belowMinimum(10_000)))
        #expect(RepaymentAmountResolver.resolve(.custom, options: options(customRange: nil), customInput: "50,000",
                                                quote: nil, now: fixedNow) == .unavailable)
    }

    @Test("Full settlement needs a fresh quote for this loan — never a client calculation")
    func settlement() {
        let opts = options()
        let quote = SettlementQuote(id: "q", loanId: "loan-1", amount: 6_123_456, principal: 6_000_000,
                                    interest: 123_456, fees: 0, validUntil: fixedNow.addingTimeInterval(600),
                                    asOf: fixedNow)
        #expect(RepaymentAmountResolver.resolve(.fullSettlement, options: opts, customInput: "", quote: nil, now: fixedNow)
                == .quoteRequired)
        #expect(RepaymentAmountResolver.resolve(.fullSettlement, options: opts, customInput: "", quote: quote, now: fixedNow)
                == .ready(6_123_456))
        #expect(RepaymentAmountResolver.resolve(.fullSettlement, options: opts, customInput: "", quote: quote,
                                                now: fixedNow.addingTimeInterval(601)) == .quoteExpired)
        let otherLoan = SettlementQuote(id: "q2", loanId: "loan-2", amount: 1, principal: 1, interest: 0, fees: 0,
                                        validUntil: fixedNow.addingTimeInterval(600), asOf: fixedNow)
        #expect(RepaymentAmountResolver.resolve(.fullSettlement, options: opts, customInput: "", quote: otherLoan,
                                                now: fixedNow) == .quoteRequired)
    }
}

// MARK: - Status → UI

@Suite("Payment status → UI state (FR-139, FR-141)")
struct PaymentPhaseTests {
    @Test("Only a backend-confirmed success looks paid", arguments: PaymentStatus.allCases)
    func onlySucceededLooksPaid(status: PaymentStatus) {
        for action in [nil, PaymentNextAction.openBankApp([])] {
            let phase = PaymentPhase(intent: intent(status, action: action))
            #expect(phase.showsPaid == (status == .succeeded), "\(status)")
        }
    }

    @Test("Processing never maps to success")
    func processingIsNotSuccess() {
        #expect(PaymentPhase(intent: intent(.processing)) == .processing(.processing))
        #expect(PaymentPhase(intent: intent(.pending)) == .processing(.pending))
        #expect(PaymentPhase(intent: intent(.created)) == .processing(.created))
        #expect(PaymentPhase(intent: intent(.processing)).isFinal == false)
    }

    @Test("A pending intent with a next action asks the customer to act")
    func requiresAction() {
        let details = BankTransferDetails(bankName: "B", accountNumber: "1", accountName: "N", reference: "R")
        #expect(PaymentPhase(intent: intent(.pending, action: .transfer(details))) == .requiresAction(.transfer(details)))
        // Once the provider is processing, the action is done — keep polling instead.
        #expect(PaymentPhase(intent: intent(.processing, action: .transfer(details))).shouldPoll)
        #expect(PaymentPhase(intent: intent(.pending, action: .transfer(details))).shouldPoll == false)
    }

    @Test("Final states and retry eligibility")
    func finals() {
        #expect(PaymentPhase(intent: intent(.failed)).allowsNewAttempt)
        #expect(PaymentPhase(intent: intent(.expired)).allowsNewAttempt)
        #expect(PaymentPhase(intent: intent(.reversed)) == .reversed(.reversed))
        #expect(PaymentPhase(intent: intent(.unknown)) == .unresolved)
        for status in PaymentStatus.allCases where !status.allowsRetry {
            #expect(PaymentPhase(intent: intent(status)).allowsNewAttempt == false, "\(status)")
        }
    }
}

// MARK: - Idempotent retry

@Suite("Idempotent retry (FR-142, FR-143, AC-10)")
struct IdempotencyTests {
    @Test("Unknown outcome resubmits the same key; known failure starts a new attempt")
    func policy() {
        #expect(PaymentRetryPolicy.decision(lastKnownStatus: nil) == .resubmitSameKey)
        #expect(PaymentRetryPolicy.decision(lastKnownStatus: .failed) == .startNewAttempt)
        #expect(PaymentRetryPolicy.decision(lastKnownStatus: .expired) == .startNewAttempt)
        for status in [PaymentStatus.created, .pending, .processing, .succeeded, .reversed, .refunded, .unknown] {
            #expect(PaymentRetryPolicy.decision(lastKnownStatus: status) == .notAllowed, "\(status)")
        }
    }

    @Test("Attempt key is stable until a new attempt is allowed")
    func attemptKey() {
        var counter = 0
        let make = { counter += 1; return "key-\(counter)" }
        var key = PaymentAttemptKey()
        #expect(key.keyForSubmission(make) == "key-1")
        #expect(key.keyForSubmission(make) == "key-1")
        key.prepareRetry(lastKnownStatus: nil)
        #expect(key.keyForSubmission(make) == "key-1")
        key.prepareRetry(lastKnownStatus: .processing)
        #expect(key.keyForSubmission(make) == "key-1")
        key.prepareRetry(lastKnownStatus: .failed)
        #expect(key.keyForSubmission(make) == "key-2")
    }

    @Test("Mock backend: the same key never charges twice")
    func repositoryIdempotency() async throws {
        let repo = MockPaymentRepository(latency: .zero)
        let request = PaymentRequest(idempotencyKey: "abc", loanId: "loan-1", purpose: .custom, amount: 50_000,
                                     methodId: "qpay", quoteId: nil)
        let first = try await repo.submitPayment(request)
        let second = try await repo.submitPayment(request)
        #expect(first.id == second.id)
        #expect(first.reference == second.reference)
        #expect(await repo.chargeCount == 1)

        let other = PaymentRequest(idempotencyKey: "def", loanId: "loan-1", purpose: .custom, amount: 50_000,
                                   methodId: "qpay", quoteId: nil)
        _ = try await repo.submitPayment(other)
        #expect(await repo.chargeCount == 2)
    }

    @Test("Mock backend: a lost response is recovered by resubmitting the same key")
    func timeoutRecovery() async throws {
        let repo = MockPaymentRepository(outcome: .timeoutOnSubmit, latency: .zero)
        let request = PaymentRequest(idempotencyKey: "abc", loanId: "loan-1", purpose: .custom, amount: 50_000,
                                     methodId: "transfer", quoteId: nil)
        await #expect(throws: RepositoryError.self) { try await repo.submitPayment(request) }
        let recovered = try await repo.submitPayment(request)
        #expect(recovered.status == .pending)
        #expect(await repo.chargeCount == 1)
        #expect(await repo.submitCallCount == 2)
    }

    @Test("Mock backend: unavailable method is rejected without a charge")
    func unavailableMethod() async throws {
        let repo = MockPaymentRepository(latency: .zero)
        let request = PaymentRequest(idempotencyKey: "abc", loanId: "loan-1", purpose: .custom, amount: 50_000,
                                     methodId: "card", quoteId: nil)
        await #expect(throws: RepositoryError.self) { try await repo.submitPayment(request) }
        #expect(await repo.chargeCount == 0)
    }
}

// MARK: - Flow model

@MainActor
@Suite("RepaymentFlowModel")
struct RepaymentFlowModelTests {
    private let fastPolling = PaymentPollPolicy(interval: .zero, maxAttempts: 4)

    private func model(_ repo: MockPaymentRepository, scenario: MockScenario = .activeLoan,
                       keys: [String] = ["key-1", "key-2", "key-3"]) throws -> RepaymentFlowModel {
        var remaining = keys
        return RepaymentFlowModel(loan: try loan(scenario), repository: repo, pollPolicy: fastPolling,
                                  makeKey: { remaining.removeFirst() }, now: { fixedNow })
    }

    @Test("Defaults: overdue loans preselect the overdue amount")
    func defaults() async throws {
        let overdue = try model(MockPaymentRepository(latency: .zero), scenario: .overdue)
        await overdue.loadOptions()
        #expect(overdue.purpose == .overdue)
        #expect(overdue.selectedMethodId == "qpay")

        let active = try model(MockPaymentRepository(latency: .zero))
        await active.loadOptions()
        #expect(active.purpose == .nextInstallment)
        #expect(active.amountToPay == (try loan()).nextInstallment?.amount)
    }

    @Test("Invalid custom amount blocks the next step")
    func invalidCustom() async throws {
        let m = try model(MockPaymentRepository(latency: .zero))
        await m.loadOptions()
        await m.select(.custom)
        m.customInput = "500"
        #expect(m.continueFromAmount() == false)
        #expect(m.showsAmountError)
        #expect(m.path.isEmpty)
        m.customInput = "50,000"
        #expect(m.continueFromAmount())
        #expect(m.path == [.method])
    }

    @Test("Full settlement loads a server quote")
    func settlementQuote() async throws {
        let m = try model(MockPaymentRepository(latency: .zero))
        await m.loadOptions()
        await m.select(.fullSettlement)
        let quote = try #require(m.quote)
        #expect(m.amountToPay == quote.amount)
    }

    @Test("Happy path: requires action → check → processing → succeeded")
    func happyPath() async throws {
        let repo = MockPaymentRepository(latency: .zero)
        let m = try model(repo)
        await m.loadOptions()
        m.continueFromAmount()
        m.continueFromMethod()
        await m.confirm()
        #expect(m.path == [.method, .review, .status])
        guard case .requiresAction(.openBankApp) = m.phase else { Issue.record("expected bank app action"); return }
        #expect(m.phase?.showsPaid == false)

        await m.checkNow()
        #expect(m.phase == .succeeded)
        #expect(m.finalStatus == .succeeded)
        #expect(await repo.chargeCount == 1)
    }

    @Test("Timeout on submit: retry reuses the key and does not double-charge (AC-10)")
    func timeoutRetry() async throws {
        let repo = MockPaymentRepository(outcome: .timeoutOnSubmit, latency: .zero)
        let m = try model(repo)
        await m.loadOptions()
        m.continueFromAmount()
        m.continueFromMethod()

        await m.confirm()
        guard case .failed = m.submission else { Issue.record("expected submission failure"); return }
        #expect(m.intent == nil)
        #expect(m.idempotencyKey == "key-1")

        await m.confirm()
        #expect(m.intent?.idempotencyKey == "key-1")
        #expect(m.submission == .idle)
        #expect(await repo.chargeCount == 1)
        #expect(await repo.submitCallCount == 2)
    }

    @Test("Known failure: a new attempt gets a new key")
    func failureNewAttempt() async throws {
        let repo = MockPaymentRepository(outcome: .fails, latency: .zero)
        let m = try model(repo)
        await m.loadOptions()
        m.continueFromAmount()
        m.continueFromMethod()
        await m.confirm()
        await m.checkNow()
        #expect(m.phase == .failed(.failed))
        #expect(m.phase?.allowsNewAttempt == true)

        m.startNewAttempt()
        #expect(m.path == [.method, .review])
        #expect(m.intent == nil)
        await m.confirm()
        #expect(m.intent?.idempotencyKey == "key-2")
        #expect(await repo.chargeCount == 2)
    }

    @Test("A new attempt is refused while the payment is in flight")
    func noRetryWhileProcessing() async throws {
        let repo = MockPaymentRepository(outcome: .staysProcessing, latency: .zero)
        let m = try model(repo)
        await m.loadOptions()
        m.continueFromAmount()
        m.continueFromMethod()
        await m.confirm()
        await m.checkNow()
        #expect(m.phase == .processing(.processing))
        m.startNewAttempt()
        #expect(m.intent != nil, "startNewAttempt must be a no-op while processing")
        await m.confirm()
        #expect(await repo.chargeCount == 1)
    }

    @Test("Polling gives up as 'delayed', never as success or failure")
    func pollingExhausted() async throws {
        let repo = MockPaymentRepository(outcome: .staysProcessing, latency: .zero)
        let m = try model(repo)
        await m.loadOptions()
        m.continueFromAmount()
        m.continueFromMethod()
        await m.confirm()
        await m.checkNow()
        #expect(m.isDelayed)
        #expect(m.phase == .processing(.processing))
        #expect(m.phase?.showsPaid == false)
        #expect(m.phase?.allowsNewAttempt == false)
    }

    @Test("Options failure surfaces a reference code")
    func optionsFailure() async throws {
        let m = try model(MockPaymentRepository(latency: .zero, failsToLoadOptions: true))
        await m.loadOptions()
        guard case .failed(let error) = m.optionsPhase else { Issue.record("expected failure"); return }
        #expect(!error.reference.isEmpty)
    }
}

// MARK: - Transactions

@Suite("Transaction history (FR-155 … FR-157)")
struct TransactionHistoryTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
        return c
    }

    private func tx(_ id: String, _ kind: Transaction.Kind, _ y: Int, _ m: Int, _ d: Int,
                    status: PaymentStatus = .succeeded) -> Transaction {
        Transaction(id: id, kind: kind, title: id, amount: kind == .disbursement ? 1_000 : -100,
                    date: calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!,
                    status: status, reference: "R-\(id)", loanContractNumber: "C", methodTitle: nil)
    }

    @Test("Groups by month, newest month and newest transaction first")
    func grouping() {
        let list = [tx("a", .repayment, 2026, 11, 3), tx("b", .repayment, 2026, 12, 1),
                    tx("c", .fee, 2026, 12, 5), tx("d", .disbursement, 2025, 12, 20),
                    tx("e", .repayment, 2027, 1, 2)]
        let months = TransactionGrouping.months(list, calendar: calendar)
        #expect(months.map(\.title) == ["2027 оны 1-р сар", "2026 оны 12-р сар", "2026 оны 11-р сар", "2025 оны 12-р сар"])
        #expect(months[1].transactions.map(\.id) == ["c", "b"])
        #expect(months.flatMap(\.transactions).count == list.count)
    }

    @Test("Same month in different years stays separate")
    func yearBoundary() {
        let months = TransactionGrouping.months([tx("a", .repayment, 2026, 12, 1), tx("b", .repayment, 2025, 12, 1)],
                                                calendar: calendar)
        #expect(months.count == 2)
    }

    @Test("Filters by type")
    func filters() {
        let list = [tx("p", .repayment, 2026, 12, 1), tx("r", .refund, 2026, 12, 2),
                    tx("d", .disbursement, 2026, 12, 3), tx("f", .fee, 2026, 12, 4)]
        func ids(_ filter: TransactionFilter) -> Set<String> {
            Set(TransactionGrouping.months(list, filter: filter, calendar: calendar).flatMap(\.transactions).map(\.id))
        }
        #expect(ids(.all) == ["p", "r", "d", "f"])
        #expect(ids(.payments) == ["p", "r"])
        #expect(ids(.disbursements) == ["d"])
        #expect(ids(.fees) == ["f"])
        #expect(TransactionGrouping.months([], calendar: calendar).isEmpty)
    }

    @Test("Receipts only for confirmed transactions")
    func receipts() {
        #expect(tx("a", .repayment, 2026, 12, 1).hasReceipt)
        for status in PaymentStatus.allCases where status != .succeeded {
            #expect(tx("a", .repayment, 2026, 12, 1, status: status).hasReceipt == false, "\(status)")
        }
        let text = tx("a", .repayment, 2026, 12, 1).receiptText(calendar: calendar)
        #expect(text.contains("R-a"))
        #expect(text.contains("2026 оны 12-р сарын 1, 12:00"))
    }

    @Test("Mock scenarios")
    func mock() async throws {
        let populated = try MockTransactionRepository(now: fixedNow).list()
        #expect(populated.contains { $0.status == .processing })
        #expect(Set(populated.map(\.id)).count == populated.count)
        #expect(try MockTransactionRepository(scenario: .empty).list().isEmpty)
        #expect(throws: RepositoryError.self) { try MockTransactionRepository(scenario: .failure).list() }
    }

    @MainActor
    @Test("View model loads and filters")
    func viewModelFilters() async {
        let vm = TransactionsViewModel(repository: MockTransactionRepository(latency: .zero, now: fixedNow))
        await vm.load()
        guard case .loaded(let list) = vm.phase else { Issue.record("expected loaded"); return }
        #expect(!list.isEmpty)
        vm.filter = .fees
        #expect(vm.months.flatMap(\.transactions).allSatisfy { $0.kind == .fee })
    }
}

@Suite("Transactions masthead")
struct TransactionMastheadTests {
    private func tx(_ id: String, _ amount: Decimal, _ status: PaymentStatus, day: Int, month: Int = 12) -> Transaction {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
        let date = calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9, minute: 5))!
        return Transaction(id: id, kind: .repayment, title: "Төлөлт", amount: amount, date: date, status: status,
                           reference: id, loanContractNumber: "C-1", methodTitle: nil)
    }

    @Test("Only succeeded outgoing payments count as paid (FR-141)")
    func confirmedPaidOut() {
        let month = TransactionMonth(year: 2026, month: 12, transactions: [
            tx("a", -100, .succeeded, day: 1), tx("b", -50, .pending, day: 2),
            tx("c", -70, .failed, day: 3), tx("d", 500, .succeeded, day: 4),
        ])
        #expect(month.confirmedPaidOut == 100)
        #expect(month.unsettledCount == 1)
    }

    @Test("Masthead skips a month with only pending/failed payments")
    func summaryMonthSkipsZero() {
        let december = TransactionMonth(year: 2026, month: 12, transactions: [tx("p", -50, .pending, day: 2)])
        let november = TransactionMonth(year: 2026, month: 11, transactions: [tx("s", -80, .succeeded, day: 5, month: 11)])
        #expect(TransactionGrouping.summaryMonth([december, november])?.month == 11)
        #expect(TransactionGrouping.summaryMonth([december])?.month == 12)
    }

    @Test("Row date omits the year")
    func rowDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 9, minute: 41))!
        #expect(TransactionGrouping.rowDate(date, calendar: calendar) == "12-р сарын 6, 09:41")
    }
}
