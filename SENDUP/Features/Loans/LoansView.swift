import SwiftUI

/// Зээл tab — the customer's loans first, then product discovery (FR-041, FR-125).
/// Home stays an active-loan dashboard; choosing and applying for a product happens here.
struct LoansView: View {
    @State private var viewModel: HomeViewModel
    @State private var applyingFor: ApplyTarget?
    private let dependencies: AppDependencies

    /// Wraps the product so `fullScreenCover(item:)` gets a stable identity.
    struct ApplyTarget: Identifiable {
        let product: LoanProduct
        var id: String { product.id }
    }

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: HomeViewModel(repository: dependencies.dashboard))
        self.dependencies = dependencies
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
                    case .loaded(let snapshot, let layout):
                        myLoans(snapshot)
                        products(snapshot, isOverdue: layout.isOverdue)
                    }
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
            }
            .background(AppColors.background)
            .navigationTitle("Зээл")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { DiscreetModeToggle() } }
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .navigationDestination(for: Loan.self) { LoanDetailView(loan: $0) }
            .fullScreenCover(item: $applyingFor) { target in
                LoanApplicationFlow(repository: dependencies.application, product: target.product) { _ in
                    applyingFor = nil
                    Task { await viewModel.refresh() }
                }
            }
        }
    }

    // MARK: Sections

    @ViewBuilder private func myLoans(_ snapshot: DashboardSnapshot) -> some View {
        sectionTitle("Миний зээл")
        if let application = snapshot.application, application.isInProgress {
            ApplicationStatusCard(application: application, emphasis: .standard)
        }
        let active = snapshot.loans.filter { $0.status != .closed }
        let closed = snapshot.loans.filter { $0.status == .closed }
        ForEach(active) { loan in
            NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                .buttonStyle(.plain)
        }
        ForEach(closed) { loan in
            NavigationLink(value: loan) { ClosedLoanRow(loan: loan) }
                .buttonStyle(.plain)
        }
        if snapshot.loans.isEmpty && !(snapshot.application?.isInProgress ?? false) {
            Text("Танд одоогоор идэвхтэй зээл байхгүй байна.")
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
        }
    }

    @ViewBuilder private func products(_ snapshot: DashboardSnapshot, isOverdue: Bool) -> some View {
        if !snapshot.products.isEmpty {
            sectionTitle("Зээлийн бүтээгдэхүүн")
            if isOverdue {
                // FR-123: no new-credit promotion while a payment is overdue.
                InlineNotice(tone: .warning, systemImage: "exclamationmark.triangle.fill",
                             text: "Хугацаа хэтэрсэн төлбөрөө төлсний дараа шинэ зээл хүсэх боломжтой.")
            }
            ForEach(snapshot.products) { product in
                ProductDetailCard(product: product, canApply: !isOverdue) {
                    applyingFor = ApplyTarget(product: product)
                }
            }
            Text("Хүү, хэмжээ нь урьдчилсан. Эцсийн нөхцөл таны хүсэлтийг шалгасны дараа санал болон гэрээнд тусгагдана.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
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

// MARK: - Product card

/// One product with everything needed to decide before applying: limits, rate, term, requirements.
struct ProductDetailCard: View {
    let product: LoanProduct
    var canApply = true
    let onApply: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: product.id == "salary" ? "briefcase.fill" : "bag.fill")
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(AppColors.textOnPrimary)
                    .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                    .background(AppColors.mint, in: AppRadius.shape(AppRadius.md))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(product.name)
                        .font(AppTypography.sectionTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text(product.tagline)
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                fact(value: MoneyFormat.amount(product.maxAmount), label: "хүртэл")
                fact(value: PercentFormat.text(product.monthlyRateFromPercent) + "-аас", label: "сарын хүү")
                fact(value: "\(product.maxTermMonths) сар", label: "хүртэлх хугацаа")
            }
            if !product.requirements.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text("Шаардлага")
                        .font(AppTypography.footnote.weight(.semibold))
                        .foregroundStyle(AppColors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(product.requirements, id: \.self) { requirement in
                        Label {
                            Text(requirement).fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "checkmark").foregroundStyle(AppColors.primaryText)
                        }
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                    }
                }
            }
            if canApply {
                // Secondary: a list of cards must not become a wall of green (70/20/10).
                AppButton(title: "Тооцоолж, хүсэлт гаргах", systemImage: "arrow.up.right",
                          variant: .secondary, action: onApply)
            }
        }
        .bentoCard()
    }

    private func fact(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .financialFont(AppTypography.cardTitle.weight(.bold).italic())
                .foregroundStyle(AppColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Small pieces

/// A closed loan, compact: it is history, not something to act on.
private struct ClosedLoanRow: View {
    let loan: Loan
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(loan.productName)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                Text("Гэрээ \(loan.contractNumber) · \(MoneyFormat.amount(loan.principal, hidden: hideBalances))")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            StatusBadge(loan.status)
            Image(systemName: "chevron.right")
                .font(AppTypography.caption.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
        }
        .bentoCard()
        .contentShape(Rectangle())
    }
}

#Preview("Active") { LoansView(dependencies: .mock(scenario: .activeLoan)) }
#Preview("Overdue") { LoansView(dependencies: .mock(scenario: .overdue)) }
#Preview("New") { LoansView(dependencies: .mock(scenario: .newCustomer)) }
