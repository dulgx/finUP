import SwiftUI

/// Гүйлгээ tab — transaction history grouped by month (FR-155 … FR-159). Owns its NavigationStack.
struct TransactionsView: View {
    @State private var viewModel: TransactionsViewModel
    @State private var showsStatement = false

    init(repository: any TransactionRepository) {
        _viewModel = State(initialValue: TransactionsViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                    if let month = viewModel.latestMonth {
                        MonthSummaryMasthead(month: month)
                    }
                    Picker("Гүйлгээний төрөл", selection: $viewModel.filter) {
                        ForEach(TransactionFilter.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(viewModel.phase == .loading)
                    .sensoryFeedback(.selection, trigger: viewModel.filter)

                    content
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
            }
            .background(AppColors.background)
            .navigationTitle("Гүйлгээ")
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .navigationDestination(for: Transaction.self) { TransactionDetailView(transaction: $0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsStatement = true } label: { Image(systemName: "doc.text") }
                        .accessibilityLabel("Хуулга авах")
                }
            }
            .sheet(isPresented: $showsStatement) { StatementRequestSheet() }
        }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            // Same shape as the real list, so nothing jumps when data arrives.
            if let placeholder = try? MockTransactionRepository().list() {
                list(TransactionGrouping.months(placeholder))
                    .skeleton(true)
            }
        case .failed(let error):
            ErrorStateView(message: error.message, reference: error.reference,
                           isRetrying: viewModel.isRetrying) { Task { await viewModel.retry() } }
                .bentoCard()
                .padding(.top, AppSpacing.md)
        case .loaded:
            let months = viewModel.months
            if months.isEmpty {
                EmptyStateView(systemImage: "list.bullet.rectangle", title: "Гүйлгээ алга",
                               message: viewModel.filter.emptyMessage,
                               actionTitle: viewModel.filter == .all ? nil : "Бүгдийг харах",
                               action: viewModel.filter == .all ? nil : { viewModel.filter = .all })
                    .bentoCard()
                    .padding(.top, AppSpacing.md)
            } else {
                list(months)
            }
        }
    }

    private func list(_ months: [TransactionMonth]) -> some View {
        // Editorial table: month openers on the page, rows separated by rules, no boxes.
        LazyVStack(alignment: .leading, spacing: AppSpacing.xs) {
            ForEach(months) { month in
                MonthHeader(month: month)
                VStack(spacing: 0) {
                    ForEach(month.transactions) { tx in
                        NavigationLink(value: tx) { TransactionRow(transaction: tx) }
                            .buttonStyle(.plain)
                        if tx.id != month.transactions.last?.id {
                            Divider().overlay(AppColors.hairline).padding(.leading, 52)
                        }
                    }
                }
                .padding(.bottom, AppSpacing.md)
            }
        }
    }
}

/// One transaction in the list (design-system §6.3 `TransactionRow`).
struct TransactionRow: View {
    let transaction: Transaction
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.sm) {
            Image(systemName: transaction.kind.systemImage)
                .font(.system(size: AppIconSize.sm, weight: .semibold))
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: 40, height: 40)
                .background(AppColors.primarySoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(transaction.title)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(TransactionGrouping.rowDate(transaction.date))
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
                // Only non-final or unsuccessful states need a badge; a plain row means confirmed.
                if !transaction.status.isConfirmedPaid {
                    StatusBadge(transaction.status)
                }
            }
            // Text column takes all remaining width; a Spacer here would split it 50/50 and wrap titles.
            .frame(maxWidth: .infinity, alignment: .leading)
            AmountView(value: transaction.amount, font: AppTypography.body.weight(.heavy).italic(), signed: true)
                .fixedSize()
            Image(systemName: "chevron.right")
                .font(AppTypography.caption.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, AppSpacing.sm)
        .frame(minHeight: AppHitTarget.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityText: String {
        let direction = transaction.amount < 0 ? "Зарлага" : "Орлого"
        return "\(transaction.title), \(direction) \(MoneyFormat.spoken(transaction.amount.magnitude, hidden: hideBalances)), "
            + "\(RepaymentDateFormat.dateTime(transaction.date)), \(transaction.status.badge.label)"
    }
}

/// Masthead: what the customer paid in the latest month with activity — confirmed payments only.
struct MonthSummaryMasthead: View {
    let month: TransactionMonth
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 44

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                Kicker(text: "\(month.month)-р сард төлсөн")
                Spacer(minLength: AppSpacing.xs)
                DiscreetModeToggle()
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(AppColors.textOnPrimary)
                    .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .padding(.vertical, -AppSpacing.sm)
                    .padding(.trailing, -AppSpacing.sm)
            }
            AmountView(value: month.confirmedPaidOut, font: MastheadFont.font(size: min(figureSize, 80)))
                .tracking(-1.5)
            HStack(spacing: AppSpacing.xs) {
                Text("\(month.transactions.count) гүйлгээ")
                if month.unsettledCount > 0 {
                    Text("·").accessibilityHidden(true)
                    Text("\(month.unsettledCount) боловсруулж байна")
                        .foregroundStyle(AppColors.textOnPrimary)
                }
            }
            .font(AppTypography.footnote.weight(.semibold))
            .foregroundStyle(AppColors.textOnPrimaryMuted)
        }
        .mastheadCard()
    }
}

/// "▬ 2026 / 12-р сар" — the year as a kicker, the month set large, with a rule above.
private struct MonthHeader: View {
    let month: TransactionMonth

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
            Kicker(text: "\(month.year)")
            Text("\(month.month)-р сар")
                .font(AppTypography.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
        }
        .padding(.top, AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(AppColors.hairline).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(month.title)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Statement request (FR-159). Placeholder until the statement API and PDF format are agreed (FR-160).
struct StatementRequestSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.cardGap) {
                    EmptyStateView(systemImage: "doc.text.magnifyingglass", title: "Хуулга удахгүй",
                                   message: "Сонгосон хугацааны зээлийн хуулгыг PDF хэлбэрээр авах боломж удахгүй нэмэгдэнэ. Одоогоор гүйлгээ бүрийн баримтыг дэлгэрэнгүй хэсгээс хуваалцах боломжтой.")
                        .bentoCard()
                }
                .padding(AppSpacing.screenMargin)
            }
            .background(AppColors.background)
            .navigationTitle("Хуулга")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Хаах") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("Populated") { TransactionsView(repository: MockTransactionRepository(latency: .milliseconds(400))) }
#Preview("Empty") { TransactionsView(repository: MockTransactionRepository(scenario: .empty, latency: .zero)) }
#Preview("Failure") { TransactionsView(repository: MockTransactionRepository(scenario: .failure, latency: .zero)) }
#Preview("Dark") {
    TransactionsView(repository: MockTransactionRepository(latency: .zero)).preferredColorScheme(.dark)
}
