import Foundation

/// Transaction history API (FR §13: Transactions). Phase 06 uses `MockTransactionRepository`.
protocol TransactionRepository: Sendable {
    /// All transactions for the signed-in customer, any order. Filtering and grouping are client-side display only.
    func transactions() async throws -> [Transaction]
}
