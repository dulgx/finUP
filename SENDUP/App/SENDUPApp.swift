import SwiftUI

@main
struct SENDUPApp: App {
    /// The authentication API arrives with the API layer; until then sign-in runs against the mock.
    private let auth: any AuthRepository = MockAuthRepository()

    init() {
        AppNavigationBar.applyEditorialTitles()
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(auth: auth) { signOut in
                #if DEBUG
                DebugScenarioRoot(onSignOut: signOut)
                #else
                // Production repository arrives with the API layer; mock keeps Release builds compiling.
                RootTabView(dependencies: .mock(), onSignOut: signOut)
                #endif
            }
        }
    }
}

#if DEBUG
/// Rebuilds the whole tab tree when the debug mock scenario changes (Home greeting long-press menu).
///
/// The scenario is observed in a View, not in the `App` struct: an `@AppStorage` property on `App`
/// does not reliably re-run the scene body on a real device, so the menu's checkmark moved but the
/// screens kept the old data.
private struct DebugScenarioRoot: View {
    @AppStorage(DebugSettings.mockScenarioKey) private var scenario = MockScenario.activeLoan.rawValue
    let onSignOut: () -> Void

    var body: some View {
        RootTabView(dependencies: .mock(scenario: MockScenario(rawValue: scenario) ?? .activeLoan),
                    onSignOut: onSignOut)
            .id(scenario)
    }
}
#endif
