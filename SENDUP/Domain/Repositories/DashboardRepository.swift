import Foundation

/// Source of the Home dashboard. The production implementation will call the lender's API
/// (FR §13: Loans, Applications, Eligibility, Transactions); Phase 03 uses `MockDashboardRepository`.
protocol DashboardRepository: Sendable {
    func loadDashboard() async throws -> DashboardSnapshot
}

/// A customer-safe failure with a support reference (FR-192, FR-198).
struct RepositoryError: Error, Hashable, Sendable {
    let message: String
    let reference: String
}
