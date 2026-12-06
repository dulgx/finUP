import Foundation
import Observation

/// Loading / loaded / failed for a single read-only resource (FAQ, contact, tickets).
@MainActor
@Observable
final class SupportLoader<Value: Sendable> {
    enum Phase {
        case loading
        case loaded(Value)
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var isRetrying = false
    private let fetchValue: @Sendable () async throws -> Value

    init(_ fetch: @escaping @Sendable () async throws -> Value) {
        self.fetchValue = fetch
    }

    var value: Value? {
        if case .loaded(let value) = phase { return value }
        return nil
    }

    func load() async {
        if value != nil { return }
        phase = .loading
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
            phase = .loaded(try await fetchValue())
        } catch is CancellationError {
            // View went away mid-load.
        } catch {
            // A failed refresh keeps what is on screen (FR-195).
            if value != nil { return }
            phase = .failed(error as? RepositoryError ?? Self.unknownError)
        }
    }

    private static var unknownError: RepositoryError {
        RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN")
    }
}

/// Complaint / support request form (FR-183 … FR-187).
@MainActor
@Observable
final class ComplaintFormViewModel {
    private(set) var draft = ComplaintDraft()

    func setCategory(_ category: ComplaintCategory?) { draft.category = category }

    /// Hard caps so typing and pasting stop at the limit.
    func setSubject(_ text: String) {
        draft.subject = ComplaintValidation.clamped(text, to: ComplaintValidation.subjectLimit)
    }

    func setDescription(_ text: String) {
        draft.description = ComplaintValidation.clamped(text, to: ComplaintValidation.descriptionLimit)
    }

    /// Field errors appear only after the first submit attempt, not while the customer is typing.
    private(set) var submitAttempted = false
    private(set) var isSubmitting = false
    private(set) var submittedTicket: SupportTicket?
    var submitError: RepositoryError?

    /// One key per form session, reused on every retry so a timed-out request that actually
    /// reached the server is not filed twice (FR-194).
    let idempotencyKey: String

    private let repository: any SupportRepository

    init(repository: any SupportRepository, idempotencyKey: String = UUID().uuidString) {
        self.repository = repository
        self.idempotencyKey = idempotencyKey
    }

    var issues: [ComplaintField: String] { ComplaintValidation.issues(draft) }
    var remainingCharacters: Int { ComplaintValidation.remaining(draft.description) }
    var hasChanges: Bool { draft != ComplaintDraft() }

    func visibleIssue(_ field: ComplaintField) -> String? {
        submitAttempted ? issues[field] : nil
    }

    func submit() async {
        submitAttempted = true
        guard issues.isEmpty, !isSubmitting, submittedTicket == nil else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            submittedTicket = try await repository.submitComplaint(draft, idempotencyKey: idempotencyKey)
        } catch is CancellationError {
        } catch {
            submitError = error as? RepositoryError
                ?? RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN")
        }
    }
}
