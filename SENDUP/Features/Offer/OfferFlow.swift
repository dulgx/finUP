import SwiftUI

/// Approved loan → offer → contract → disbursement (FR §8.3).
///
/// Public entry point for Phase 05. Owns its own `NavigationStack`; present it full-screen.
/// `onFinish(true)` is called only after the backend confirmed the disbursement (AC-07);
/// every other exit (close, decline, failure) reports `false`.
///
/// ```swift
/// .fullScreenCover(isPresented: $showOffer) {
///     OfferFlow(repository: MockOfferRepository(), applicationReference: app.reference) { disbursed in
///         showOffer = false
///         if disbursed { Task { await home.refresh() } }
///     }
/// }
/// ```
struct OfferFlow: View {
    enum Route: Hashable {
        case contract(LoanOffer, OfferAcceptance)
        case signed(LoanOffer, SignedContract)
        case disbursement(LoanOffer, SignedContract)
    }

    private let repository: any OfferRepository
    private let onFinish: (Bool) -> Void

    @State private var offerViewModel: OfferViewModel
    @State private var path: [Route] = []

    init(repository: any OfferRepository, applicationReference: String,
         onFinish: @escaping (Bool /* disbursed */) -> Void) {
        self.repository = repository
        self.onFinish = onFinish
        _offerViewModel = State(initialValue: OfferViewModel(repository: repository,
                                                             applicationReference: applicationReference))
    }

    var body: some View {
        NavigationStack(path: $path) {
            OfferView(viewModel: offerViewModel,
                      onAccepted: { offer, acceptance in path.append(.contract(offer, acceptance)) },
                      onClose: { onFinish(false) })
                .navigationDestination(for: Route.self, destination: destination)
        }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .contract(let offer, let acceptance):
            ContractView(repository: repository, offer: offer, acceptance: acceptance,
                         onSigned: { signed in
                             // Replace the contract screen: a signed contract can't be revisited for signing.
                             path = [.signed(offer, signed)]
                         },
                         onClose: { onFinish(false) })
        case .signed(let offer, let signed):
            ContractSignedView(offer: offer, signed: signed,
                               onContinue: { path.append(.disbursement(offer, signed)) },
                               onClose: { onFinish(false) })
        case .disbursement(let offer, let signed):
            DisbursementView(repository: repository, offer: offer, signed: signed, onFinish: onFinish)
        }
    }
}

#Preview("Flow") {
    OfferFlow(repository: MockOfferRepository(latency: .milliseconds(500)),
              applicationReference: "SND-2026-004812") { _ in }
}

#Preview("Flow · disbursement failure") {
    OfferFlow(repository: MockOfferRepository(scenario: .disbursementFailure, latency: .milliseconds(500)),
              applicationReference: "SND-2026-004812") { _ in }
}
