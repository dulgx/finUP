import SwiftUI

/// The session gate: onboarding → sign-in → lock → the app (FR-001 … FR-019, FR-178).
/// `content` receives the sign-out action for the Profile tab.
struct AppRootView<Content: View>: View {
    @State private var session: SessionStore
    private let auth: any AuthRepository
    private let content: (_ signOut: @escaping () -> Void) -> Content

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue

    init(auth: any AuthRepository, session: SessionStore? = nil,
         @ViewBuilder content: @escaping (_ signOut: @escaping () -> Void) -> Content) {
        self.auth = auth
        _session = State(initialValue: session ?? SessionStore(auth: auth))
        self.content = content
    }

    var body: some View {
        ZStack {
            switch session.phase {
            case .onboarding:
                OnboardingView { withAnimation(AppMotion.standard) { session.finishOnboarding() } }
                    .transition(.opacity)
            case .signedOut:
                SignInFlowView(model: SignInFlowModel(auth: auth, session: session))
                    .transition(.opacity)
            case .locked:
                LockScreenView(session: session)
                    .transition(.opacity)
            case .unlocked:
                content { Task { await session.signOut() } }
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.standard, value: session.phase)
        // Applied here so sign-in, lock and every sheet presented below follow the same choice.
        .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .system).colorScheme)
        .overlay {
            // Hide balances from the app-switcher snapshot.
            if scenePhase != .active && session.phase == .unlocked { PrivacyCover() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: session.didEnterBackground()
            case .active:     session.willEnterForeground()
            default:          break
            }
        }
    }
}
