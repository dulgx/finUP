import Foundation

/// FAQ, contact channels, and support requests (FR §13: Support). Failures are `RepositoryError`.
protocol SupportRepository: Sendable {
    func loadFAQ() async throws -> [FAQItem]
    func loadContact() async throws -> SupportContact
    func loadTickets() async throws -> [SupportTicket]
    /// Submits a complaint. The same `idempotencyKey` must return the same ticket
    /// instead of creating a duplicate (FR-194).
    func submitComplaint(_ draft: ComplaintDraft, idempotencyKey: String) async throws -> SupportTicket
}
