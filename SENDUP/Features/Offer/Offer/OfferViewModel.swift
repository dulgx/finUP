import Foundation
import Observation

@MainActor
@Observable
final class OfferViewModel {
    enum Phase: Equatable {
        case loading
        case loaded(LoanOffer)
        case failed(RepositoryError)
        /// The customer declined; the flow shows a closing result.
        case declined
    }

    enum Action: Equatable {
        case idle
        case accepting
        case declining
    }

    /// Why an action failed, in customer language.
    enum ActionFailure: Equatable {
        case expired
        case changed
        case server(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var action: Action = .idle
    private(set) var actionFailure: ActionFailure?
    /// Set once the backend accepted this exact version (FR-098). Going back to the offer
    /// screen then continues to the contract instead of accepting again.
    private(set) var acceptance: OfferAcceptance?
    private(set) var isRetrying = false

    private let repository: any OfferRepository
    let applicationReference: String

    init(repository: any OfferRepository, applicationReference: String) {
        self.repository = repository
        self.applicationReference = applicationReference
    }

    var offer: LoanOffer? {
        if case .loaded(let offer) = phase { offer } else { nil }
    }

    func load() async {
        if case .loaded = phase { return }
        phase = .loading
        await fetch()
    }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    /// The accept button is enabled only for a consistent, unexpired offer (AC-05).
    func canAccept(now: Date) -> Bool {
        guard let offer, action == .idle else { return false }
        return offer.cost.isConsistent && OfferExpiry.isAcceptable(expiresAt: offer.expiresAt, now: now)
    }

    /// Accepts exactly the version on screen. Returns the acceptance on success.
    func accept(now: Date = .now) async -> OfferAcceptance? {
        if let acceptance { return acceptance }
        guard let offer, action == .idle else { return nil }
        guard OfferExpiry.isAcceptable(expiresAt: offer.expiresAt, now: now) else {
            actionFailure = .expired
            return nil
        }
        action = .accepting
        actionFailure = nil
        defer { action = .idle }
        do {
            let result = try await repository.acceptOffer(id: offer.id, version: offer.version)
            acceptance = result
            return result
        } catch {
            actionFailure = Self.failure(from: error)
            return nil
        }
    }

    func decline() async {
        guard let offer, action == .idle, acceptance == nil else { return }
        action = .declining
        actionFailure = nil
        defer { action = .idle }
        do {
            try await repository.declineOffer(id: offer.id, version: offer.version)
            phase = .declined
        } catch {
            actionFailure = Self.failure(from: error)
        }
    }

    func dismissFailure() { actionFailure = nil }

    /// FR-099: the backend has a newer version — load it; the customer must review and accept again.
    func reloadChangedOffer() async {
        actionFailure = nil
        acceptance = nil
        phase = .loading
        await fetch()
    }

    private func fetch() async {
        do {
            let offer = try await repository.loadOffer(applicationReference: applicationReference)
            phase = .loaded(offer)
        } catch is CancellationError {
            // View went away mid-load.
        } catch let error as RepositoryError {
            phase = .failed(error)
        } catch {
            phase = .failed(RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN"))
        }
    }

    static func failure(from error: any Error) -> ActionFailure {
        switch error {
        case OfferFlowError.offerExpired: .expired
        case OfferFlowError.offerChanged: .changed
        case let error as RepositoryError: .server(error)
        default: .server(RepositoryError(message: "Тодорхойгүй алдаа гарлаа. Дахин оролдоно уу.",
                                         reference: "SND-UNKNOWN"))
        }
    }
}
