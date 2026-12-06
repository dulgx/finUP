import Foundation

/// Every repository the app needs, created once at launch and passed down explicitly.
/// Swapping mocks for the API layer later changes only `AppDependencies.mock(...)` → `.live(...)`.
struct AppDependencies: Sendable {
    let dashboard: any DashboardRepository
    let application: any ApplicationRepository
    let payment: any PaymentRepository
    let transactions: any TransactionRepository
    let offer: any OfferRepository
    let profile: any ProfileRepository
    let notifications: any NotificationRepository
    let support: any SupportRepository

    static func mock(scenario: MockScenario = .activeLoan) -> AppDependencies {
        AppDependencies(
            dashboard: MockDashboardRepository(scenario: scenario),
            application: MockApplicationRepository(),
            payment: MockPaymentRepository(),
            transactions: MockTransactionRepository(),
            offer: MockOfferRepository(),
            profile: MockProfileRepository(),
            notifications: MockNotificationRepository(),
            support: MockSupportRepository()
        )
    }
}
