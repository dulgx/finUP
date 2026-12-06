import SwiftUI

/// Repayment flow for one loan (FR §7.16, §8.4). Present as a sheet; it owns its NavigationStack.
///
/// `onFinish` receives the last backend status of the submitted payment, or `nil` when the
/// customer left before submitting. Only `.succeeded` means paid (FR-141); refresh the loan either way.
struct RepaymentFlow: View {
    private let onFinish: (PaymentStatus?) -> Void
    @State private var model: RepaymentFlowModel

    init(loan: Loan, repository: any PaymentRepository, onFinish: @escaping (PaymentStatus?) -> Void) {
        self.init(model: RepaymentFlowModel(loan: loan, repository: repository), onFinish: onFinish)
    }

    init(model: RepaymentFlowModel, onFinish: @escaping (PaymentStatus?) -> Void) {
        self.onFinish = onFinish
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack(path: $model.path) {
            RepaymentAmountView(model: model, onCancel: { onFinish(nil) })
                .navigationDestination(for: RepaymentFlowModel.Route.self) { route in
                    switch route {
                    case .method: RepaymentMethodView(model: model, onCancel: { onFinish(nil) })
                    case .review: RepaymentReviewView(model: model, onCancel: { onFinish(nil) })
                    case .status: RepaymentStatusView(model: model, onFinish: { onFinish(model.finalStatus) })
                    }
                }
        }
        // A submission in flight must not be swiped away mid-request.
        .interactiveDismissDisabled(model.submission == .submitting || model.intent != nil)
    }
}

// MARK: - Step 1: amount

struct RepaymentAmountView: View {
    @Bindable var model: RepaymentFlowModel
    let onCancel: () -> Void

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                RepaymentLoanHeader(loan: model.loan)
                switch model.optionsPhase {
                case .loading:
                    ProgressView("Уншиж байна")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.huge)
                case .failed(let error):
                    ErrorStateView(message: error.message, reference: error.reference) {
                        Task { await model.loadOptions() }
                    }
                    .bentoCard()
                case .loaded(let options):
                    loaded(options)
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppColors.background)
        .navigationTitle("Төлөлт хийх")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Болих", action: onCancel) }
            ToolbarItem(placement: .primaryAction) { DiscreetModeToggle() }
        }
        .safeAreaInset(edge: .bottom) {
            if model.options != nil, !model.purposes.isEmpty {
                AppButton(title: "Үргэлжлүүлэх") { model.continueFromAmount() }
                    .padding(.horizontal, AppSpacing.screenMargin)
                    .padding(.vertical, AppSpacing.sm)
                    .background(AppColors.background)
            }
        }
        .task { if model.options == nil { await model.loadOptions() } }
    }

    @ViewBuilder private func loaded(_ options: RepaymentOptions) -> some View {
        if model.purposes.isEmpty {
            EmptyStateView(systemImage: "checkmark.circle", title: "Төлөх дүн алга",
                           message: "Энэ зээлд одоогоор төлөх дүн байхгүй байна.")
                .bentoCard()
        } else {
            FlowSectionTitle(text: "Хэдийг төлөх вэ?")
            ForEach(model.purposes, id: \.self) { purpose in
                option(purpose, options: options)
            }
            InlineNotice(tone: .info, systemImage: "info.circle.fill", text: options.allocationNote)
        }
    }

    @ViewBuilder
    private func option(_ purpose: RepaymentPurpose, options: RepaymentOptions) -> some View {
        let selected = model.purpose == purpose
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SelectableCard(isSelected: selected, accessibilityLabel: optionLabel(purpose, options: options),
                           action: { Task { await model.select(purpose) } }) {
                Text(purpose.title)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                optionDetail(purpose, options: options)
            }
            if selected && purpose == .custom, let range = options.customRange {
                RepaymentAmountField(text: $model.customInput, range: range,
                                     error: model.showsAmountError ? customError : nil)
            }
            if selected && purpose == .fullSettlement {
                SettlementQuoteCard(model: model)
            }
        }
    }

    @ViewBuilder
    private func optionDetail(_ purpose: RepaymentPurpose, options: RepaymentOptions) -> some View {
        switch purpose {
        case .overdue:
            if let amount = options.overdueAmount {
                AmountView(value: amount, font: AppTypography.metric)
                StatusBadge(LoanStatus.overdue)
            }
        case .nextInstallment:
            if let installment = options.nextInstallment {
                AmountView(value: installment.amount, font: AppTypography.metric)
                Text("\(installment.number)-р төлөлт · \(DueCountdown.dateText(installment.dueDate))")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
        case .custom:
            if let range = options.customRange {
                Text("\(MoneyFormat.amount(range.lowerBound, hidden: hideBalances)) – \(MoneyFormat.amount(range.upperBound, hidden: hideBalances))")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
        case .fullSettlement:
            Text("Хаалтын дүнг зээлийн системээс шинээр авна.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
    }

    private var customError: String? {
        if case .invalid(let error) = model.resolution { return error.message(hidden: hideBalances) }
        return nil
    }

    private func optionLabel(_ purpose: RepaymentPurpose, options: RepaymentOptions) -> String {
        switch purpose {
        case .overdue:
            "\(purpose.title), \(MoneyFormat.spoken(options.overdueAmount ?? 0, hidden: hideBalances))"
        case .nextInstallment:
            "\(purpose.title), \(MoneyFormat.spoken(options.nextInstallment?.amount ?? 0, hidden: hideBalances))"
        case .custom, .fullSettlement:
            purpose.title
        }
    }
}

/// Loan context at the top of the amount step (FR-134).
struct RepaymentLoanHeader: View {
    let loan: Loan

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(loan.productName)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text("Гэрээ \(loan.contractNumber)")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
                Spacer()
                StatusBadge(loan.status)
            }
            BentoCardHeader(title: "Үлдэгдэл")
            AmountView(value: loan.outstanding, font: AppTypography.display)
            AsOfLabel(date: loan.asOf)
        }
        .bentoCard(.featured)
    }
}

/// Server quote for full early settlement (FR-146). Shown as received; never recomputed.
private struct SettlementQuoteCard: View {
    let model: RepaymentFlowModel
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        Group {
            switch model.quotePhase {
            case .idle, .loading:
                HStack(spacing: AppSpacing.sm) {
                    ProgressView()
                    Text("Хаалтын дүнг авч байна…")
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: AppHitTarget.minimum, alignment: .leading)
            case .failed(let error):
                ErrorStateView(message: error.message, reference: error.reference) {
                    Task { await model.loadQuote() }
                }
            case .loaded(let quote):
                loaded(quote)
            }
        }
        .bentoCard()
    }

    @ViewBuilder private func loaded(_ quote: SettlementQuote) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: "Хаалтын дүн", systemImage: "seal")
            AmountView(value: quote.amount, font: AppTypography.metric)
            DetailRow(label: "Үндсэн зээл", value: MoneyFormat.amount(quote.principal, hidden: hideBalances))
            DetailRow(label: "Хүү", value: MoneyFormat.amount(quote.interest, hidden: hideBalances))
            DetailRow(label: "Шимтгэл", value: MoneyFormat.amount(quote.fees, hidden: hideBalances))
            if model.resolution == .quoteExpired {
                InlineNotice(tone: .warning, systemImage: "clock.badge.exclamationmark",
                             text: "Үнийн саналын хугацаа дууссан. Шинэчилнэ үү.")
                AppButton(title: "Шинэчлэх", systemImage: "arrow.clockwise", variant: .secondary) {
                    Task { await model.loadQuote() }
                }
            } else {
                Text("\(RepaymentDateFormat.time(quote.validUntil)) хүртэл хүчинтэй · зээлийн системийн үнийн санал")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
    }
}

/// Numeric amount input with live grouping, min/max helper, and error state (design-system §6.2).
/// Private to this feature until the shared input component lands.
private struct RepaymentAmountField: View {
    @Binding var text: String
    let range: ClosedRange<Decimal>
    let error: String?

    @FocusState private var focused: Bool
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text("Төлөх дүн")
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
            HStack(spacing: AppSpacing.xs) {
                TextField("0", text: $text)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .financialFont(AppTypography.metric)
                    .foregroundStyle(AppColors.textPrimary)
                    .accessibilityLabel("Төлөх дүн, төгрөгөөр")
                    .onChange(of: text) { _, new in
                        let formatted = RepaymentAmountValidator.formatInput(new)
                        if formatted != new { text = formatted }
                    }
                Text(MoneyFormat.symbol)
                    .font(AppTypography.metric)
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 54)
            .background(AppColors.surface, in: AppRadius.shape(AppRadius.control))
            .overlay(AppRadius.shape(AppRadius.control).strokeBorder(borderColor, lineWidth: focused || error != nil ? 1.5 : 1))
            .background {
                if focused && error == nil {
                    AppRadius.shape(AppRadius.control + 3).stroke(AppColors.primaryFill.opacity(0.2), lineWidth: 3).padding(-3)
                }
            }
            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.danger.text)
                    .accessibilityLabel("Алдаа: \(error)")
            } else {
                Text("Хамгийн бага \(MoneyFormat.amount(range.lowerBound, hidden: hideBalances)), хамгийн их \(MoneyFormat.amount(range.upperBound, hidden: hideBalances))")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
        }
        .sensoryFeedback(.error, trigger: error) { _, new in new != nil }
        .onAppear { focused = text.isEmpty }
    }

    private var borderColor: Color {
        if error != nil { return AppColors.danger.text }
        return focused ? AppColors.primaryFill : AppColors.hairline
    }
}

#Preview("Amount — active") {
    RepaymentFlow(loan: try! MockDashboardRepository(scenario: .activeLoan).snapshot().loans[0],
                  repository: MockPaymentRepository(latency: .milliseconds(300))) { _ in }
}

#Preview("Amount — overdue, dark") {
    RepaymentFlow(loan: try! MockDashboardRepository(scenario: .overdue).snapshot().loans[0],
                  repository: MockPaymentRepository(latency: .milliseconds(300))) { _ in }
        .preferredColorScheme(.dark)
}
