import SwiftUI

/// Нүүр — the dashboard adapts to the customer's state (FR-115).
/// Card order per state: design-system.md §7 (Module: Home).
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var notice: String?
    @State private var path = NavigationPath()
    @State private var sheet: Sheet?
    private let dependencies: AppDependencies
    /// Switches the root tab (avatar → Профайл, "Бүх гүйлгээ" → Гүйлгээ).
    private let onSelectTab: (RootTabView.TabID) -> Void
    var now: Date = .now

    enum Destination: Hashable { case faq, contact }

    /// Full flows presented over Home. Each owns its NavigationStack.
    enum Sheet: Identifiable {
        case application(LoanProduct?)
        case repayment(Loan)
        case offer(applicationReference: String)

        var id: String {
            switch self {
            case .application(let product): "application-\(product?.id ?? "any")"
            case .repayment(let loan):      "repayment-\(loan.id)"
            case .offer(let reference):     "offer-\(reference)"
            }
        }
    }

    #if DEBUG
    @AppStorage(DebugSettings.mockScenarioKey) private var scenario = MockScenario.activeLoan.rawValue
    #endif

    init(dependencies: AppDependencies, onSelectTab: @escaping (RootTabView.TabID) -> Void = { _ in }) {
        _viewModel = State(initialValue: HomeViewModel(repository: dependencies.dashboard))
        self.dependencies = dependencies
        self.onSelectTab = onSelectTab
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
            // The greeting is the header; an empty bar would only add height. The discreet-mode
            // eye lives on the balance card, the debug menu on a long-press of the greeting.
            .toolbar(.hidden, for: .navigationBar)
            // Without a bar, scrolled content would show through behind the status bar.
            .overlay(alignment: .top) {
                GeometryReader { proxy in
                    AppColors.background
                        .frame(height: proxy.safeAreaInsets.top)
                        .ignoresSafeArea(edges: .top)
                }
                .allowsHitTesting(false)
            }
            .navigationDestination(for: Loan.self) { LoanDetailView(loan: $0, now: now) }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .faq:     FAQView(repository: dependencies.support)
                case .contact: ContactView(repository: dependencies.support)
                }
            }
            .fullScreenCover(item: $sheet) { sheet in
                flow(for: sheet)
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
                #if DEBUG
                // The greeting (and its long-press menu) is not shown here, so keep a way back.
                Menu {
                    debugMenu
                } label: {
                    Label("Сценари солих", systemImage: "ladybug")
                        .font(AppTypography.footnote.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(minHeight: AppHitTarget.minimum)
                }
                #endif
            }
            .padding(.top, AppSpacing.xl)
        }
    }

    private func dashboard(_ snapshot: DashboardSnapshot, _ layout: HomeLayout) -> some View {
        // Numbered sections read like a magazine index: "01 Төлөлт", "02 Сүүлийн гүйлгээ", "03 Тусламж".
        let paymentSections = if case .activeLoan = layout.hero { 1 } else { 0 }
        let activityIndex = paymentSections + 1
        let helpIndex = activityIndex + (layout.showsActivity ? 1 : 0)
        return VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            HomeHeader(firstName: snapshot.customerFirstName, now: now, onAvatar: { onSelectTab(.profile) })
                .padding(.vertical, AppSpacing.xs)
                #if DEBUG
                .contextMenu { debugMenu }
                #endif

            hero(layout.hero, snapshot: snapshot)

            if layout.showsApplicationCard, let application = snapshot.application {
                ApplicationStatusCard(application: application, emphasis: .standard)
            }
            if layout.showsProducts {
                ProductsCard(products: snapshot.products) { sheet = .application($0) }
            }
            if layout.showsActivity {
                EditorialSectionHeader(index: activityIndex, title: "Сүүлийн гүйлгээ",
                                       actionTitle: "Бүгд", action: { onSelectTab(.transactions) })
                RecentActivityCard(items: snapshot.recentActivity)
            }
            EditorialSectionHeader(index: helpIndex, title: "Тусламж")
            helpRow
        }
    }

    @ViewBuilder
    private func hero(_ hero: HomeHero, snapshot: DashboardSnapshot) -> some View {
        switch hero {
        case .overdue(let loan, let overdue):
            OverdueHeroCard(loan: loan, overdue: overdue,
                            onPay: { sheet = .repayment(loan) },
                            onHelp: { path.append(Destination.contact) })
            BalanceCardLink(loan: loan, emphasis: .standard)

        case .activeLoan(let loan):
            BalanceCardLink(loan: loan)
            EditorialSectionHeader(index: 1, title: "Төлөлт")
            if let next = loan.nextInstallment {
                BentoRow {
                    NextPaymentCard(installment: next)
                    DueDateCard(installment: next, now: now)
                }
            }
            RepaymentProgressCard(loan: loan)
            // One primary action at full width; the extra payment is a different job
            // (prepaying principal), so it is a described row, not a twin button.
            AppButton(title: "Төлөлт хийх", systemImage: "arrow.left.arrow.right") {
                sheet = .repayment(loan)
            }
            ExtraPaymentRow { soon("Нэмэлт төлөлт — Release 1.1.") }

        case .application(let application):
            ApplicationStatusCard(application: application, isMasthead: true)
            if application.status == .approved {
                AppButton(title: "Саналаа харах", systemImage: "doc.text.magnifyingglass") {
                    sheet = .offer(applicationReference: application.reference)
                }
            }

        case .completed(let loan):
            CompletedLoanCard(loan: loan,
                              onContract: { soon("Гэрээ — Phase 05-д хэрэгжинэ.") },
                              onHistory: { path.append(loan) })
            // New loan is secondary to the closure record (§20D).
            if let eligibility = snapshot.eligibility {
                AvailableLimitCard(eligibility: eligibility) { sheet = .application(nil) }
            }

        case .newCustomer(let eligibility):
            // The masthead carries the brand; a second green block (BrandPromoCard) would dilute it.
            AvailableLimitCard(eligibility: eligibility, isMasthead: true) { sheet = .application(nil) }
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

    // MARK: Debug

    #if DEBUG
    @ViewBuilder private var debugMenu: some View {
        Picker("Mock scenario", selection: $scenario) {
            ForEach(MockScenario.allCases) { Text($0.title).tag($0.rawValue) }
        }
    }
    #endif

    // MARK: Helpers

    private var noticeBinding: Binding<Bool> {
        Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
    }

    private func soon(_ message: String) { notice = message }

    @ViewBuilder private func flow(for sheet: Sheet) -> some View {
        switch sheet {
        case .application(let product):
            LoanApplicationFlow(repository: dependencies.application, product: product) { _ in
                self.sheet = nil
                Task { await viewModel.refresh() }
            }
        case .repayment(let loan):
            // Refresh in every case: only the backend decides whether the loan changed (FR-141).
            RepaymentFlow(loan: loan, repository: dependencies.payment) { _ in
                self.sheet = nil
                Task { await viewModel.refresh() }
            }
        case .offer(let reference):
            OfferFlow(repository: dependencies.offer, applicationReference: reference) { _ in
                self.sheet = nil
                Task { await viewModel.refresh() }
            }
        }
    }
}

#if DEBUG
enum DebugSettings {
    static let mockScenarioKey = "debug.mockScenario"
}
#endif

#Preview("Active") { HomeView(dependencies: .mock(scenario: .activeLoan)) }
#Preview("Overdue") { HomeView(dependencies: .mock(scenario: .overdue)) }
#Preview("New") { HomeView(dependencies: .mock(scenario: .newCustomer)) }
#Preview("Dark") {
    HomeView(dependencies: .mock(scenario: .activeLoan)).preferredColorScheme(.dark)
}
