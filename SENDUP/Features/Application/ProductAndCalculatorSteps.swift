import SwiftUI

// MARK: - Product selection (FR-039, FR-040; design-system §8 screen 1)

struct ProductSelectionStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void

    var body: some View {
        let errors = viewModel.visibleErrors(for: .product)
        ApplicationStepScaffold(step: .product, position: viewModel.position(of: .product),
                                isOffline: viewModel.isOffline, primaryTitle: "Үргэлжлүүлэх",
                                onPrimary: { viewModel.advance(from: .product) }, onClose: onClose) {
            Text("Танд тохирох зээлийг сонгоно уу.")
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
            if viewModel.products.isEmpty {
                EmptyStateView(systemImage: "tray", title: "Одоогоор бүтээгдэхүүн алга",
                               message: "Танд санал болгох зээлийн бүтээгдэхүүн одоогоор байхгүй байна.")
                    .bentoCard()
            }
            ForEach(viewModel.products) { product in
                ProductOptionCard(product: product, isSelected: viewModel.draft.product?.id == product.id) {
                    viewModel.choose(product)
                }
            }
            InputMessage(error: errors[.product])
        }
    }
}

struct ProductOptionCard: View {
    let product: LoanProduct
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                HStack(alignment: .top) {
                    Image(systemName: product.id == "salary" ? "briefcase.fill" : "bag.fill")
                        .font(.system(size: AppIconSize.md, weight: .semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                        .background(AppColors.primarySoft, in: AppRadius.shape(AppRadius.md))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(product.name).font(AppTypography.cardTitle).foregroundStyle(AppColors.textPrimary)
                        Text(product.tagline).font(AppTypography.footnote).foregroundStyle(AppColors.textSecondary)
                    }
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: AppIconSize.lg))
                        .foregroundStyle(isSelected ? AppColors.primaryText : AppColors.hairline)
                        .accessibilityHidden(true)
                }
                VStack(spacing: AppSpacing.xxs) {
                    SummaryRow(label: "Дүн",
                               value: "\(MoneyFormat.amount(product.minAmount)) – \(MoneyFormat.amount(product.maxAmount))")
                    SummaryRow(label: "Хугацаа", value: "\(product.maxTermMonths) сар хүртэл")
                    SummaryRow(label: "Сарын хүү", value: "\(PercentFormat.text(product.monthlyRateFromPercent))-аас")
                }
                .monospacedDigit()
            }
            .bentoCard()
            .overlay {
                if isSelected {
                    AppRadius.shape(AppRadius.card).strokeBorder(AppColors.primaryFill, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Calculator (FR §7.6, design-system §9, AC-03)

struct CalculatorStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void

    @State private var typedAmount: Decimal?
    @State private var showsSchedule = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        let errors = viewModel.visibleErrors(for: .calculator)
        ApplicationStepScaffold(step: .calculator, position: viewModel.position(of: .calculator),
                                isOffline: viewModel.isOffline, primaryTitle: "Үргэлжлүүлэх",
                                onPrimary: {
                                    commitTypedAmount()
                                    viewModel.advance(from: .calculator)
                                },
                                onClose: onClose) {
            if let product = viewModel.draft.product, let rules = viewModel.rules, let estimate = viewModel.estimate {
                productHeader(product, rules: rules)
                amountCard(rules, error: errors[.amount])
                termCard(rules, error: errors[.term])
                estimateCard(estimate, rules: rules)
                scheduleCard(estimate)
            }
        }
        .onAppear { typedAmount = viewModel.draft.amount }
        .onChange(of: viewModel.draft.amount) { _, amount in typedAmount = amount }
    }

    private func commitTypedAmount() {
        if typedAmount != viewModel.draft.amount { viewModel.setAmount(typedAmount) }
    }

    private func productHeader(_ product: LoanProduct, rules: CalculatorRules) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(product.name).font(AppTypography.cardTitle).foregroundStyle(AppColors.textPrimary)
                Text("Сарын хүү \(PercentFormat.text(rules.monthlyRatePercent))-аас")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
            Spacer()
            if viewModel.steps.first == .product {
                Button("Солих") { viewModel.edit(.product) }
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(minHeight: AppHitTarget.minimum)
                    .accessibilityLabel("Бүтээгдэхүүн солих")
            }
        }
        .bentoCard()
    }

    private func amountCard(_ rules: CalculatorRules, error: String?) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            AppAmountField(label: "Зээлийн хэмжээ", value: $typedAmount,
                           helper: "\(MoneyFormat.amount(rules.minAmount)) – \(MoneyFormat.amount(rules.maxAmount)), "
                                + "\(MoneyFormat.amount(rules.amountStep))-өөр",
                           error: error,
                           onEditingEnded: commitTypedAmount)
            Slider(value: Binding(
                       get: { Double(rules.stepIndex(of: viewModel.draft.amount)) },
                       set: { viewModel.setAmountStep(Int($0.rounded())) }),
                   in: 0...Double(max(rules.stepCount, 1)), step: 1)
                .tint(AppColors.primaryFill)
                .accessibilityLabel("Зээлийн хэмжээ")
                .accessibilityValue(MoneyFormat.spoken(viewModel.draft.amount))
                .sensoryFeedback(.selection, trigger: viewModel.draft.amount)
            HStack {
                Text(MoneyFormat.amount(rules.minAmount))
                Spacer()
                Text(MoneyFormat.amount(rules.maxAmount))
            }
            .font(AppTypography.caption)
            .foregroundStyle(AppColors.textSecondary)
            .monospacedDigit()
            .accessibilityHidden(true)
        }
        .bentoCard()
    }

    private func termCard(_ rules: CalculatorRules, error: String?) -> some View {
        let index = rules.termOptions.firstIndex(of: viewModel.draft.termMonths)
        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text("Хугацаа")
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityHidden(true)
            AppStepper(label: "Зээлийн хугацаа", valueText: "\(viewModel.draft.termMonths) сар",
                       canDecrement: (index ?? 0) > 0,
                       canIncrement: (index ?? rules.termOptions.count) < rules.termOptions.count - 1,
                       onDecrement: { viewModel.shiftTerm(by: -1) },
                       onIncrement: { viewModel.shiftTerm(by: 1) })
            InputMessage(helper: "\(rules.termOptions.first ?? 1) – \(rules.termOptions.last ?? 1) сар", error: error)
        }
        .bentoCard()
    }

    private func estimateCard(_ estimate: LoanEstimate, rules: CalculatorRules) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Сарын төлөлт · эхний сар", systemImage: "function")
            AmountView(value: estimate.firstPayment, provenance: .estimated, font: AppTypography.display)
            if estimate.termMonths > 1 {
                Text("Үлдэгдэл буурах тусам төлөлт буурна. Сүүлийн сар: "
                     + "\(AmountDisplay.estimatePrefix)\(MoneyFormat.amount(estimate.lastPayment, hidden: hideBalances))")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider().overlay(AppColors.hairline)
            VStack(spacing: AppSpacing.xs) {
                BreakdownRow(label: "Зээлийн хэмжээ", value: estimate.principal, provenance: nil)
                BreakdownRow(label: "Нийт хүү", value: estimate.totalInterest)
                BreakdownRow(label: "Шимтгэл", value: estimate.fee)
                BreakdownRow(label: "Нийт төлөх дүн", value: estimate.totalRepayment, emphasized: true)
            }
            Divider().overlay(AppColors.hairline)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                SummaryRow(label: "Хүү",
                           value: "Сарын \(PercentFormat.text(rules.monthlyRatePercent)) · жилийн \(PercentFormat.text(rules.annualNominalRatePercent)) (нэрлэсэн)")
                SummaryRow(label: "Төлөлтийн арга", value: "\(rules.method.title), сар бүр")
            }
            EstimateDisclaimer(estimatedAt: viewModel.estimatedAt)
        }
        .bentoCard(.featured)
    }

    private func scheduleCard(_ estimate: LoanEstimate) -> some View {
        DisclosureGroup(isExpanded: $showsSchedule) {
            VStack(spacing: 0) {
                ForEach(estimate.schedule) { row in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(row.number)-р сар")
                            .font(AppTypography.supporting)
                            .foregroundStyle(AppColors.textPrimary)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(AmountDisplay(value: row.payment, provenance: .estimated, signed: false,
                                               masked: hideBalances).text)
                                .font(AppTypography.supporting.weight(.semibold))
                                .foregroundStyle(AppColors.textPrimary)
                            Text("Үндсэн \(MoneyFormat.amount(row.principal, hidden: hideBalances)) · Хүү \(MoneyFormat.amount(row.interest, hidden: hideBalances))")
                                .font(AppTypography.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                        .monospacedDigit()
                    }
                    .padding(.vertical, AppSpacing.xs)
                    .accessibilityElement(children: .combine)
                    if row.number != estimate.schedule.count { Divider().overlay(AppColors.hairline) }
                }
            }
            .padding(.top, AppSpacing.xs)
        } label: {
            Text("Төлөлтийн хуваарь (урьдчилсан)")
                .font(AppTypography.cardTitle)
                .foregroundStyle(AppColors.textPrimary)
                .frame(minHeight: AppHitTarget.minimum, alignment: .leading)
        }
        .tint(AppColors.primaryText)
        .bentoCard()
    }
}

#Preview("Calculator · light") {
    NavigationStack {
        CalculatorStep(viewModel: LoanApplicationViewModel(repository: MockApplicationRepository(latency: .zero),
                                                           product: MockDashboardRepository.products[0]),
                       onClose: {})
    }
}

#Preview("Calculator · dark") {
    NavigationStack {
        CalculatorStep(viewModel: LoanApplicationViewModel(repository: MockApplicationRepository(latency: .zero),
                                                           product: MockDashboardRepository.products[1]),
                       onClose: {})
    }
    .preferredColorScheme(.dark)
}
