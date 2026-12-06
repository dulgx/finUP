import SwiftUI

/// Five primary destinations (design-system.md §7, FR §6). Native TabView → system Liquid Glass tab bar.
struct RootTabView: View {
    enum TabID: Hashable { case home, loans, transactions, notifications, profile }

    let dependencies: AppDependencies
    @State private var selection: TabID = .home
    @State private var unreadCount = 0

    var body: some View {
        TabView(selection: $selection) {
            Tab("Нүүр", systemImage: "house", value: .home) {
                HomeView(repository: dependencies.dashboard, supportRepository: dependencies.support)
            }
            Tab("Зээл", systemImage: "banknote", value: .loans) {
                LoansView(repository: dependencies.dashboard)
            }
            Tab("Гүйлгээ", systemImage: "list.bullet.rectangle", value: .transactions) {
                PlaceholderTab(title: "Гүйлгээ", systemImage: "list.bullet.rectangle",
                               message: "Гүйлгээний түүх, баримт, хуулга энд харагдана.")
            }
            Tab("Мэдэгдэл", systemImage: "bell", value: .notifications) {
                NotificationsView(repository: dependencies.notifications,
                                  onRoute: route,
                                  onUnreadCountChange: { unreadCount = $0 })
            }
            .badge(unreadCount)
            Tab("Профайл", systemImage: "person.crop.circle", value: .profile) {
                ProfileView(repository: dependencies.profile, supportRepository: dependencies.support)
            }
        }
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

/// Зээл tab — active and past loans, current application (FR-125).
struct LoansView: View {
    @State private var viewModel: HomeViewModel

    init(repository: any DashboardRepository) {
        _viewModel = State(initialValue: HomeViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                    switch viewModel.phase {
                    case .loading:
                        ProgressView().frame(maxWidth: .infinity).padding(.top, AppSpacing.huge)
                    case .failed(let error):
                        ErrorStateView(message: error.message, reference: error.reference,
                                       isRetrying: viewModel.isRetrying) { Task { await viewModel.retry() } }
                            .bentoCard()
                    case .loaded(let snapshot, _):
                        loaded(snapshot)
                    }
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
            }
            .background(AppColors.background)
            .navigationTitle("Зээл")
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .navigationDestination(for: Loan.self) { LoanDetailView(loan: $0) }
        }
    }

    @ViewBuilder private func loaded(_ snapshot: DashboardSnapshot) -> some View {
        if let application = snapshot.application, application.isInProgress {
            ApplicationStatusCard(application: application, emphasis: .standard)
        }
        let active = snapshot.loans.filter { $0.status != .closed }
        let closed = snapshot.loans.filter { $0.status == .closed }
        if !active.isEmpty {
            sectionTitle("Идэвхтэй")
            ForEach(active) { loan in
                NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                    .buttonStyle(.plain)
            }
        }
        if !closed.isEmpty {
            sectionTitle("Хаагдсан")
            ForEach(closed) { loan in
                NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                    .buttonStyle(.plain)
            }
        }
        if snapshot.loans.isEmpty && snapshot.application == nil {
            EmptyStateView(systemImage: "banknote", title: "Танд зээл байхгүй байна",
                           message: "Зээлийн бүтээгдэхүүнүүдтэй танилцаж, боломжоо шалгаарай.")
                .bentoCard()
            ProductsCard(products: snapshot.products) { _ in }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.sectionTitle)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.top, AppSpacing.sm)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct PlaceholderTab: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        NavigationStack {
            ScrollView {
                EmptyStateView(systemImage: systemImage, title: "Удахгүй", message: message)
                    .bentoCard()
                    .padding(AppSpacing.screenMargin)
            }
            .background(AppColors.background)
            .navigationTitle(title)
        }
    }
}
