import Foundation
import Observation

@MainActor
@Observable
final class TransactionsViewModel {
    enum Phase: Equatable {
        case loading
        case loaded([Transaction])
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var isRetrying = false
    var filter: TransactionFilter = .all

    private let repository: any TransactionRepository
    private let calendar: Calendar

    init(repository: any TransactionRepository, calendar: Calendar = .current) {
        self.repository = repository
        self.calendar = calendar
    }

    var months: [TransactionMonth] {
        guard case .loaded(let transactions) = phase else { return [] }
        return TransactionGrouping.months(transactions, filter: filter, calendar: calendar)
    }

    /// Masthead month across ALL transactions (ignores the filter); see `TransactionGrouping.summaryMonth`.
    var latestMonth: TransactionMonth? {
        guard case .loaded(let transactions) = phase else { return nil }
        return TransactionGrouping.summaryMonth(TransactionGrouping.months(transactions, calendar: calendar))
    }

    func load() async {
        if case .loaded = phase { return }
        phase = .loading
        await fetch()
    }

    /// Pull-to-refresh keeps the list on screen if it fails (FR-195).
    func refresh() async { await fetch() }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    private func fetch() async {
        do {
            phase = .loaded(try await repository.transactions())
        } catch is CancellationError {
        } catch {
            if case .loaded = phase { return }
            phase = .failed((error as? RepositoryError)
                ?? RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-TXN-UNKNOWN"))
        }
    }
}
