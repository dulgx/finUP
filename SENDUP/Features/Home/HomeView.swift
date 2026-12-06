import SwiftUI

/// Нүүр — the dashboard adapts to the customer's state (FR-115).
/// Card order per state: design-system.md §7 (Module: Home).
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var notice: String?
    @State private var path = NavigationPath()
    private let supportRepository: any SupportRepository
    var now: Date = .now

    enum Destination: Hashable { case faq, contact }

    #if DEBUG
    @AppStorage(DebugSettings.mockScenarioKey) private var scenario = MockScenario.activeLoan.rawValue
    #endif

    init(repository: any DashboardRepository, supportRepository: any SupportRepository = MockSupportRepository()) {
        _viewModel = State(initialValue: HomeViewModel(repository: repository))
        self.supportRepository = supportRepository
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                content
                    .padding(.horizontal, AppSpacing.screenMargin)
                    .padding(.bottom, AppSpacing.xl)
            }
            .background(AppColors.background)
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .toolbar { toolbar }
            .navigationDestination(for: Loan.self) { LoanDetailView(loan: $0, now: now) }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .faq:     FAQView(repository: supportRepository)
                case .contact: ContactView(repository: supportRepository)
                }
            }
            .alert("Удахгүй", isPresented: noticeBinding, presenting: notice) { _ in
                Button("Ойлголоо", role: .cancel) {}
            } message: { Text($0) }
        }
    }

    // MARK: Phases

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            // Same shape as the real dashboard, so nothing jumps when data arrives.
            if let placeholder = try? MockDashboardRepository(scenario: .activeLoan, now: now).snapshot() {
                dashboard(placeholder, HomeLayout.make(from: placeholder))
                    .skeleton(true)
            }
        case .loaded(let snapshot, let layout):
            dashboard(snapshot, layout)
        case .failed(let error):
            VStack(spacing: AppSpacing.cardGap) {
                ErrorStateView(message: error.message, reference: error.reference,
                               isRetrying: viewModel.isRetrying) {
                    Task { await viewModel.retry() }
                }
                .bentoCard()
                helpRow
            }
            .padding(.top, AppSpacing.xl)
        }
    }

    private func dashboard(_ snapshot: DashboardSnapshot, _ layout: HomeLayout) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            HomeHeader(firstName: snapshot.customerFirstName)
                .padding(.vertical, AppSpacing.xs)

            hero(layout.hero, snapshot: snapshot)

            if layout.showsApplicationCard, let application = snapshot.application {
                ApplicationStatusCard(application: application, emphasis: .standard)
            }
            if layout.showsActivity {
                RecentActivityCard(items: snapshot.recentActivity)
            }
            if layout.showsProducts {
                ProductsCard(products: snapshot.products) { soon("\($0.name) — Phase 04-д хэрэгжинэ.") }
            }
            helpRow
        }
    }

    @ViewBuilder
    private func hero(_ hero: HomeHero, snapshot: DashboardSnapshot) -> some View {
        switch hero {
        case .overdue(let loan, let overdue):
            OverdueHeroCard(loan: loan, overdue: overdue,
                            onPay: { soon("Төлбөр — Phase 06-д хэрэгжинэ.") },
                            onHelp: { path.append(Destination.contact) })
            NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                .buttonStyle(.plain)

        case .activeLoan(let loan):
            NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan) }
                .buttonStyle(.plain)
            if let next = loan.nextInstallment {
                BentoRow {
                    NextPaymentCard(installment: next)
                    DueDateCard(installment: next, now: now)
                }
            }
            RepaymentProgressCard(loan: loan)
            BentoRow {
                AppButton(title: "Төлөлт хийх", systemImage: "arrow.left.arrow.right") {
                    soon("Төлбөр — Phase 06-д хэрэгжинэ.")
                }
                AppButton(title: "Нэмэлт төлөлт", variant: .secondary) {
                    soon("Нэмэлт төлөлт — Release 1.1.")
                }
            }

        case .application(let application):
            ApplicationStatusCard(application: application)

        case .completed(let loan):
            CompletedLoanCard(loan: loan,
                              onContract: { soon("Гэрээ — Phase 05-д хэрэгжинэ.") },
                              onHistory: { path.append(loan) })
            // New loan is secondary to the closure record (§20D).
            if let eligibility = snapshot.eligibility {
                AvailableLimitCard(eligibility: eligibility) { soon("Зээлийн хүсэлт — Phase 04-д хэрэгжинэ.") }
            }

        case .newCustomer(let eligibility):
            AvailableLimitCard(eligibility: eligibility) { soon("Зээлийн хүсэлт — Phase 04-д хэрэгжинэ.") }
            BrandPromoCard()
        }
    }

    private var helpRow: some View {
        BentoRow {
            ShortcutTile(title: "Түгээмэл асуулт", systemImage: "questionmark.circle") {
                path.append(Destination.faq)
            }
            ShortcutTile(title: "Холбоо барих", systemImage: "phone") {
                path.append(Destination.contact)
            }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) { DiscreetModeToggle() }
        #if DEBUG
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Picker("Mock scenario", selection: $scenario) {
                    ForEach(MockScenario.allCases) { Text($0.title).tag($0.rawValue) }
                }
            } label: {
                Image(systemName: "ladybug")
            }
            .accessibilityLabel("Debug: mock scenario")
        }
        #endif
    }

    // MARK: Helpers

    private var noticeBinding: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }

    private func soon(_ message: String) { notice = message }
}

#if DEBUG
enum DebugSettings {
    static let mockScenarioKey = "debug.mockScenario"
}
#endif

#Preview("Active") { HomeView(repository: MockDashboardRepository(scenario: .activeLoan, latency: .zero)) }
#Preview("Overdue") { HomeView(repository: MockDashboardRepository(scenario: .overdue, latency: .zero)) }
#Preview("New") { HomeView(repository: MockDashboardRepository(scenario: .newCustomer, latency: .zero)) }
#Preview("Dark") {
    HomeView(repository: MockDashboardRepository(scenario: .activeLoan, latency: .zero)).preferredColorScheme(.dark)
}
