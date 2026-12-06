import Foundation
import Observation

/// State of one repayment flow: amount → method → review → status (FR §8.4).
@MainActor
@Observable
final class RepaymentFlowModel {
    enum Route: Hashable { case method, review, status }

    enum OptionsPhase: Equatable {
        case loading
        case loaded(RepaymentOptions)
        case failed(RepositoryError)
    }

    enum QuotePhase: Equatable {
        case idle
        case loading
        case loaded(SettlementQuote)
        case failed(RepositoryError)
    }

    enum Submission: Equatable {
        case idle
        case submitting
        /// No answer from the backend. Retrying resubmits the same idempotency key (AC-10).
        case failed(RepositoryError)
    }

    let loan: Loan
    var path: [Route] = []

    private(set) var optionsPhase: OptionsPhase = .loading
    private(set) var purpose: RepaymentPurpose = .nextInstallment
    var customInput = ""
    /// Show the custom-amount error only after the customer has tried to continue.
    private(set) var showsAmountError = false
    private(set) var quotePhase: QuotePhase = .idle
    var selectedMethodId: String?

    private(set) var submission: Submission = .idle
    private(set) var intent: PaymentIntent?
    private(set) var phase: PaymentPhase?
    /// Polling ran out of attempts while the payment is still processing.
    private(set) var isDelayed = false
    private(set) var isChecking = false
    private(set) var lastChecked: Date?

    private var attemptKey = PaymentAttemptKey()
    private let repository: any PaymentRepository
    private let makeKey: () -> String
    private let pollPolicy: PaymentPollPolicy
    private let now: () -> Date

    init(loan: Loan,
         repository: any PaymentRepository,
         pollPolicy: PaymentPollPolicy = .standard,
         makeKey: @escaping () -> String = { UUID().uuidString },
         now: @escaping () -> Date = { .now }) {
        self.loan = loan
        self.repository = repository
        self.pollPolicy = pollPolicy
        self.makeKey = makeKey
        self.now = now
    }

    // MARK: - Amount

    var options: RepaymentOptions? {
        if case .loaded(let options) = optionsPhase { return options }
        return nil
    }

    var purposes: [RepaymentPurpose] { options.map(RepaymentAmountResolver.purposes(for:)) ?? [] }

    var quote: SettlementQuote? {
        if case .loaded(let quote) = quotePhase { return quote }
        return nil
    }

    var resolution: AmountResolution {
        guard let options else { return .unavailable }
        return RepaymentAmountResolver.resolve(purpose, options: options, customInput: customInput,
                                               quote: quote, now: now())
    }

    var amountToPay: Decimal? {
        if case .ready(let amount) = resolution { return amount }
        return nil
    }

    func loadOptions() async {
        optionsPhase = .loading
        do {
            let options = try await repository.repaymentOptions(for: loan)
            optionsPhase = .loaded(options)
            if let purpose = RepaymentAmountResolver.defaultPurpose(for: options) { self.purpose = purpose }
            if selectedMethodId == nil {
                selectedMethodId = options.methods.first(where: \.isAvailable)?.id
            }
        } catch is CancellationError {
        } catch {
            optionsPhase = .failed(Self.customerError(error))
        }
    }

    func select(_ purpose: RepaymentPurpose) async {
        self.purpose = purpose
        showsAmountError = false
        if purpose == .fullSettlement, quote == nil || resolution == .quoteExpired {
            await loadQuote()
        }
    }

    func loadQuote() async {
        quotePhase = .loading
        do {
            quotePhase = .loaded(try await repository.settlementQuote(for: loan))
        } catch is CancellationError {
            quotePhase = .idle
        } catch {
            quotePhase = .failed(Self.customerError(error))
        }
    }

    /// Returns `true` when the flow moved on.
    @discardableResult
    func continueFromAmount() -> Bool {
        guard amountToPay != nil else {
            showsAmountError = true
            return false
        }
        path.append(.method)
        return true
    }

    // MARK: - Method

    var selectedMethod: PaymentMethod? {
        options?.methods.first { $0.id == selectedMethodId && $0.isAvailable }
    }

    func continueFromMethod() {
        guard selectedMethod != nil else { return }
        path.append(.review)
    }

    // MARK: - Submit

    /// Submits the payment. Repeated calls within one attempt reuse the idempotency key,
    /// so a retry after a lost response never creates a second charge (FR-142, AC-10).
    func confirm() async {
        guard submission != .submitting, intent == nil,
              let amount = amountToPay, let method = selectedMethod else { return }
        let request = PaymentRequest(
            idempotencyKey: attemptKey.keyForSubmission(makeKey),
            loanId: loan.id, purpose: purpose, amount: amount, methodId: method.id,
            quoteId: purpose == .fullSettlement ? quote?.id : nil)
        submission = .submitting
        do {
            let intent = try await repository.submitPayment(request)
            apply(intent)
            submission = .idle
            path.append(.status)
        } catch is CancellationError {
            submission = .idle
        } catch {
            // Outcome unknown — keep the key; the retry asks the backend for the same intent.
            attemptKey.prepareRetry(lastKnownStatus: nil)
            submission = .failed(Self.customerError(error))
        }
    }

    var idempotencyKey: String? { attemptKey.current }

    // MARK: - Status

    /// Polls while the payment is processing. Stops at a final status, at a required customer action,
    /// or after `maxAttempts` — then reports a delay instead of guessing (AC-10).
    func pollUntilSettled() async {
        isDelayed = false
        var attempts = 0
        while phase?.shouldPoll == true, attempts < pollPolicy.maxAttempts {
            do { try await Task.sleep(for: pollPolicy.interval) } catch { return }
            await refreshStatus()
            attempts += 1
        }
        if phase?.shouldPoll == true { isDelayed = true }
    }

    /// "Төлбөрөө шалгах" — after returning from a bank app, or when the result is delayed.
    func checkNow() async {
        guard !isChecking else { return }
        isChecking = true
        await refreshStatus()
        isChecking = false
        if phase?.shouldPoll == true { await pollUntilSettled() }
    }

    /// After a known `failed` / `expired` outcome only (FR-143): discard the old key and go back to review.
    func startNewAttempt() {
        guard attemptKey.prepareRetry(lastKnownStatus: intent?.status) == .startNewAttempt else { return }
        intent = nil
        phase = nil
        isDelayed = false
        lastChecked = nil
        submission = .idle
        path = [.method, .review]
    }

    /// The status reported to the presenter when the flow closes. `nil` = nothing was submitted.
    var finalStatus: PaymentStatus? { intent?.status }

    private func refreshStatus() async {
        guard let id = intent?.id else { return }
        do {
            apply(try await repository.paymentStatus(intentId: id))
        } catch {
            // A failed check says nothing about the payment — keep the current state (AC-10).
            lastChecked = lastChecked ?? now()
        }
    }

    private func apply(_ intent: PaymentIntent) {
        self.intent = intent
        phase = PaymentPhase(intent: intent)
        lastChecked = now()
    }

    private static func customerError(_ error: any Error) -> RepositoryError {
        (error as? RepositoryError)
            ?? RepositoryError(message: "Холболтод алдаа гарлаа. Дахин оролдоно уу.", reference: "SND-PAY-NET")
    }
}
