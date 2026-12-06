import Foundation
import Observation

/// State of the whole application flow. One instance per flow presentation, so every step
/// reads and writes the same draft and back navigation never loses data.
@MainActor
@Observable
final class LoanApplicationViewModel {
    enum SetupPhase: Equatable {
        case loading
        case loaded
        case failed(RepositoryError)
    }

    // MARK: State

    private(set) var setupPhase: SetupPhase = .loading
    private(set) var products: [LoanProduct] = []
    private(set) var consentDocuments: [ConsentDocument] = []

    var draft = ApplicationDraft() {
        didSet {
            // Identity must be re-verified if what was verified changed (AC-02).
            if oldValue.registerNumber != draft.registerNumber || oldValue.documentIDs != draft.documentIDs,
               draft.identity != nil, oldValue.identity == draft.identity {
                draft.identity = nil
            }
        }
    }

    var path: [ApplicationRoute] = []
    let steps: [ApplicationStep]

    /// Steps where the customer tried to continue; their errors are now shown.
    private(set) var attemptedSteps: Set<ApplicationStep> = []
    /// Incremented on a blocked "continue" — drives the error haptic.
    private(set) var validationFailures = 0

    private(set) var uploadingSides: Set<DocumentSide> = []
    private(set) var uploadError: String?
    private(set) var isVerifyingIdentity = false
    private(set) var identityError: RepositoryError?

    private(set) var isSubmitting = false
    private(set) var submitError: RepositoryError?
    private(set) var isOffline = false
    private(set) var receipt: ApplicationReceipt?

    /// When the shown estimate was calculated (FR §7.6: estimate timestamp).
    private(set) var estimatedAt: Date = .now

    /// One key per draft; every retry reuses it so the backend creates one application (FR-064).
    let idempotencyKey = UUID()

    private let repository: any ApplicationRepository
    private let clock: () -> Date

    init(repository: any ApplicationRepository, product: LoanProduct? = nil, clock: @escaping () -> Date = { .now }) {
        self.repository = repository
        self.clock = clock
        self.steps = ApplicationStep.steps(productPreselected: product != nil)
        if let product { applyProduct(product) }
    }

    // MARK: Derived

    var rules: CalculatorRules? { draft.product.map(CalculatorRules.make) }

    var estimate: LoanEstimate? {
        guard let rules else { return nil }
        return LoanCalculator.estimate(amount: draft.amount, termMonths: draft.termMonths, rules: rules)
    }

    /// "2 / 5" position of a step (FR-059).
    func position(of step: ApplicationStep) -> (index: Int, total: Int) {
        ((steps.firstIndex(of: step) ?? 0) + 1, steps.count)
    }

    /// Errors to display — only after the customer tried to continue from that step.
    func visibleErrors(for step: ApplicationStep) -> [ApplicationField: String] {
        attemptedSteps.contains(step) ? errors(for: step) : [:]
    }

    func errors(for step: ApplicationStep) -> [ApplicationField: String] {
        ApplicationValidator.errors(for: step, draft: draft, consents: consentDocuments)
    }

    var canSubmit: Bool { !isSubmitting && errors(for: .review).isEmpty }

    // MARK: Setup

    func load() async {
        if setupPhase == .loaded { return }
        setupPhase = .loading
        do {
            let setup = try await repository.loadSetup()
            products = setup.products
            consentDocuments = setup.consents
            prefill(from: setup.profile)
            // Prefer the backend's current version of a preselected product (FR-041).
            if let selected = draft.product, let fresh = setup.products.first(where: { $0.id == selected.id }),
               fresh != selected {
                applyProduct(fresh)
            }
            isOffline = false
            setupPhase = .loaded
        } catch is CancellationError {
            // Flow dismissed mid-load.
        } catch {
            isOffline = error.isConnectivityError
            setupPhase = .failed(Self.customerError(error))
        }
    }

    /// Prefill from account data without overwriting what the customer already typed (FR-060).
    private func prefill(from profile: ApplicantPrefill) {
        if draft.lastName.isEmpty { draft.lastName = profile.lastName }
        if draft.firstName.isEmpty { draft.firstName = profile.firstName }
        if draft.registerNumber.isEmpty { draft.registerNumber = profile.registerNumber }
        if draft.phone.isEmpty { draft.phone = profile.phone }
    }

    // MARK: Navigation

    /// Product picked on the product step. Keeps amount / term when still valid for the new product.
    func choose(_ product: LoanProduct) {
        guard product != draft.product else { return }
        applyProduct(product)
    }

    private func applyProduct(_ product: LoanProduct) {
        let rules = CalculatorRules.make(for: product)
        let hadChoice = draft.product != nil
        draft.product = product
        draft.amount = hadChoice ? rules.snapped(draft.amount) : rules.defaultAmount
        draft.termMonths = hadChoice ? rules.nearestTerm(to: draft.termMonths) : rules.defaultTerm
        estimatedAt = clock()
    }

    /// Validates the step and moves on, or reveals its errors (FR-061).
    @discardableResult
    func advance(from step: ApplicationStep) -> Bool {
        guard errors(for: step).isEmpty else {
            attemptedSteps.insert(step)
            validationFailures += 1
            return false
        }
        attemptedSteps.remove(step)
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else { return true }
        path.append(.step(steps[index + 1]))
        return true
    }

    /// "Засах" on the review step: go back to that step with all data intact.
    func edit(_ step: ApplicationStep) {
        if step == steps.first {
            path.removeAll()
        } else if let index = path.firstIndex(of: .step(step)) {
            path.removeSubrange((index + 1)...)
        }
    }

    // MARK: Calculator

    func setAmount(_ amount: Decimal?) {
        guard let rules else { return }
        draft.amount = rules.snapped(amount ?? rules.minAmount)
        estimatedAt = clock()
    }

    func setAmountStep(_ index: Int) {
        guard let rules else { return }
        let amount = rules.amount(atStep: index)
        guard amount != draft.amount else { return }
        draft.amount = amount
        estimatedAt = clock()
    }

    func shiftTerm(by offset: Int) {
        guard let rules, let index = rules.termOptions.firstIndex(of: draft.termMonths) else { return }
        let next = index + offset
        guard rules.termOptions.indices.contains(next) else { return }
        draft.termMonths = rules.termOptions[next]
        estimatedAt = clock()
    }

    // MARK: Consent

    func setConsent(_ kind: ConsentKind, accepted: Bool) {
        draft.acceptedConsents[kind] = accepted ? clock() : nil
    }

    // MARK: Identity

    /// Simulated capture: the mock "photo" is uploaded like a real one would be (FR-029).
    func captureDocument(_ side: DocumentSide) async {
        guard !uploadingSides.contains(side) else { return }
        uploadingSides.insert(side)
        uploadError = nil
        defer { uploadingSides.remove(side) }
        do {
            draft.documentIDs[side] = try await repository.uploadDocument(side)
            isOffline = false
        } catch is CancellationError {
        } catch {
            isOffline = error.isConnectivityError
            uploadError = Self.customerError(error).message
        }
    }

    /// Continue from the identity step: validate, verify with the backend if needed, then advance.
    func continueFromIdentity() async {
        draft.registerNumber = ApplicationValidator.normalizedRegisterNumber(draft.registerNumber)
        guard errors(for: .identity).isEmpty else {
            advance(from: .identity)
            return
        }
        if !draft.isIdentityAccepted {
            await verifyIdentity()
        }
        if draft.isIdentityAccepted {
            advance(from: .identity)
        } else {
            validationFailures += 1
        }
    }

    private func verifyIdentity() async {
        guard !isVerifyingIdentity else { return }
        isVerifyingIdentity = true
        identityError = nil
        defer { isVerifyingIdentity = false }
        do {
            draft.identity = try await repository.verifyIdentity(registerNumber: draft.registerNumber,
                                                                 documentIDs: draft.documentIDs)
            isOffline = false
        } catch is CancellationError {
        } catch {
            isOffline = error.isConnectivityError
            identityError = Self.customerError(error)
        }
    }

    // MARK: Submit

    /// Explicit submission (FR-065). Safe to call repeatedly: ignored while in flight, and every
    /// retry reuses `idempotencyKey` (FR-064, FR-194, AC-04).
    func submit() async {
        guard !isSubmitting, receipt == nil else { return }
        guard let submission = ApplicationSubmissionBuilder.make(
            draft: draft, consents: consentDocuments, idempotencyKey: idempotencyKey, now: clock())
        else {
            attemptedSteps.insert(.review)
            validationFailures += 1
            return
        }
        isSubmitting = true
        submitError = nil
        defer { isSubmitting = false }
        do {
            let receipt = try await repository.submit(submission)
            self.receipt = receipt
            isOffline = false
            // Replace the stack: the submitted application cannot be edited by going back.
            path = [.receipt]
        } catch is CancellationError {
        } catch {
            isOffline = error.isConnectivityError
            submitError = Self.customerError(error)
        }
    }

    func showTracking() {
        guard let receipt else { return }
        path.append(.tracking(applicationID: receipt.summary.id))
    }

    // MARK: Errors

    static func customerError(_ error: any Error) -> RepositoryError {
        if let error = error as? RepositoryError { return error }
        if error.isConnectivityError {
            return RepositoryError(message: "Интернэт холболтоо шалгаад дахин оролдоно уу. Таны оруулсан мэдээлэл хадгалагдсан.",
                                   reference: "SND-OFFLINE")
        }
        return RepositoryError(message: "Тодорхойгүй алдаа гарлаа. Дахин оролдоно уу.", reference: "SND-UNKNOWN")
    }
}

/// Loads and refreshes one application's status (FR-084, FR-085, FR-090).
@MainActor
@Observable
final class ApplicationTrackingViewModel {
    enum Phase: Equatable {
        case loading
        case loaded(ApplicationDetail)
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var isRetrying = false
    let applicationID: String
    private let repository: any ApplicationRepository

    init(repository: any ApplicationRepository, applicationID: String) {
        self.repository = repository
        self.applicationID = applicationID
    }

    func load() async {
        if case .loaded = phase { return }
        await fetch()
    }

    func refresh() async { await fetch() }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    private func fetch() async {
        do {
            phase = .loaded(try await repository.loadApplication(id: applicationID))
        } catch is CancellationError {
        } catch {
            // A failed refresh keeps the status already on screen (FR-195).
            if case .loaded = phase { return }
            phase = .failed(LoanApplicationViewModel.customerError(error))
        }
    }
}
