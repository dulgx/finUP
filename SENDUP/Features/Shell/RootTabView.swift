import SwiftUI

/// Five primary destinations (design-system.md §7, FR §6). Native TabView → system Liquid Glass tab bar.
struct RootTabView: View {
    enum TabID: Hashable { case home, loans, transactions, notifications, profile }

    let dependencies: AppDependencies
    /// Ends the session; the root then shows sign-in (FR-017).
    var onSignOut: () -> Void = {}
    @State private var selection: TabID = .home
    @State private var unreadCount = 0

    var body: some View {
        TabView(selection: $selection) {
            Tab("Нүүр", systemImage: "house", value: .home) {
                HomeView(dependencies: dependencies) { selection = $0 }
            }
            Tab("Зээл", systemImage: "wallet.bifold", value: .loans) {
                LoansView(dependencies: dependencies)
            }
            Tab("Гүйлгээ", systemImage: "arrow.left.arrow.right.circle", value: .transactions) {
                TransactionsView(repository: dependencies.transactions)
            }
            Tab("Мэдэгдэл", systemImage: "bell", value: .notifications) {
                NotificationsView(repository: dependencies.notifications,
                                  onRoute: route,
                                  onUnreadCountChange: { unreadCount = $0 })
            }
            .badge(unreadCount)
            Tab("Профайл", systemImage: "person.crop.circle", value: .profile) {
                ProfileView(repository: dependencies.profile, supportRepository: dependencies.support,
                            onSignOut: onSignOut)
            }
        }
        // Explicit brand tint: the global AccentColor alone is not reliably picked up by the tab bar.
        .tint(AppColors.primaryText)
    }

    /// Notification deep links land on the tab that owns the destination.
    private func route(_ route: NotificationRoute) {
        switch route {
        case .loan, .repayment, .application: selection = .loans
        case .transaction:                    selection = .transactions
        case .supportRequest, .support:       selection = .profile
        }
    }
}
