import Foundation
import Observation

@MainActor
@Observable
final class HomeViewModel {
    enum Phase: Equatable {
        case loading
        case loaded(DashboardSnapshot, HomeLayout)
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var isRetrying = false

    private let repository: any DashboardRepository

    init(repository: any DashboardRepository) {
        self.repository = repository
    }

    /// Initial load. Keeps the skeleton on screen until data arrives (FR-190).
    func load() async {
        if case .loaded = phase { return }
        phase = .loading
        await fetch()
    }

    /// Pull-to-refresh: keeps current content visible while refreshing (FR-090, FR-195).
    func refresh() async {
        await fetch()
    }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    private func fetch() async {
        do {
            let snapshot = try await repository.loadDashboard()
            phase = .loaded(snapshot, HomeLayout.make(from: snapshot))
        } catch is CancellationError {
            // View disappeared mid-load; keep whatever is on screen.
        } catch let error as RepositoryError {
            // A failed refresh must not wipe valid data the customer is looking at.
            if case .loaded = phase { return }
            phase = .failed(error)
        } catch {
            if case .loaded = phase { return }
            phase = .failed(RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN"))
        }
    }
}
