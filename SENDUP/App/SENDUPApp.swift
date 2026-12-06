import SwiftUI

@main
struct SENDUPApp: App {
    #if DEBUG
    @AppStorage(DebugSettings.mockScenarioKey) private var scenario = MockScenario.activeLoan.rawValue
    #endif

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // Rebuild the tree when the debug scenario changes so every screen reloads.
            RootTabView(repository: MockDashboardRepository(scenario: MockScenario(rawValue: scenario) ?? .activeLoan))
                .id(scenario)
            #else
            // Production repository arrives with the API layer; mock keeps Release builds compiling.
            RootTabView(repository: MockDashboardRepository(scenario: .activeLoan))
            #endif
        }
    }
}
