import SwiftUI

// MARK: - Step 2: payment method (FR-136)

struct RepaymentMethodView: View {
    @Bindable var model: RepaymentFlowModel
    let onCancel: () -> Void

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                FlowSectionTitle(text: "Төлбөрийн хэрэгсэл")
                ForEach(model.options?.methods ?? []) { method in
                    SelectableCard(isSelected: model.selectedMethodId == method.id && method.isAvailable,
                                   isEnabled: method.isAvailable,
                                   accessibilityLabel: label(method),
                                   action: { model.selectedMethodId = method.id }) {
                        HStack(alignment: .firstTextBaseline) {
                            Label(method.title, systemImage: method.kind.systemImage)
                                .font(AppTypography.body.weight(.semibold))
                                .foregroundStyle(AppColors.textPrimary)
                            Spacer(minLength: AppSpacing.xs)
                            if !method.isAvailable {
                                StatusBadge(status: BadgeStatus(label: "Удахгүй", systemImage: "clock", tone: .neutral))
                            }
                        }
                        Text(method.isAvailable ? method.subtitle : "Картаар төлөх боломж удахгүй нэмэгдэнэ.")
                            .font(AppTypography.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                        if method.isAvailable {
                            Text(feeText(method.fee))
                                .font(AppTypography.caption)
                                .foregroundStyle(AppColors.textSecondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Төлбөрийн хэрэгсэл")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Болих", action: onCancel) } }
        .safeAreaInset(edge: .bottom) {
            AppButton(title: "Үргэлжлүүлэх") { model.continueFromMethod() }
                .disabled(model.selectedMethod == nil)
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.vertical, AppSpacing.sm)
                .background(AppColors.background)
        }
    }

    private func feeText(_ fee: Decimal) -> String {
        fee > 0 ? "Шимтгэл \(MoneyFormat.amount(fee, hidden: hideBalances))" : "Шимтгэлгүй"
    }

    private func label(_ method: PaymentMethod) -> String {
        method.isAvailable ? "\(method.title). \(method.subtitle). \(feeText(method.fee))"
                           : "\(method.title). Удахгүй, одоогоор боломжгүй"
    }
}

extension PaymentMethodKind {
    var systemImage: String {
        switch self {
        case .bankApp:      "iphone.and.arrow.forward"
        case .bankTransfer: "building.columns"
        case .savedCard:    "creditcard"
        }
    }
}

// MARK: - Step 3: review and confirm (FR-137)

struct RepaymentReviewView: View {
    @Bindable var model: RepaymentFlowModel
    let onCancel: () -> Void

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    private var isSubmitting: Bool { model.submission == .submitting }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                summary
                details
                if model.purpose == .fullSettlement, let quote = model.quote, model.amountToPay != nil {
                    InlineNotice(tone: .info, systemImage: "clock",
                                 text: "Хаалтын дүн \(RepaymentDateFormat.time(quote.validUntil)) хүртэл хүчинтэй.")
                }
                if model.amountToPay == nil {
                    InlineNotice(tone: .warning, systemImage: "clock.badge.exclamationmark",
                                 text: "Хаалтын үнийн саналын хугацаа дууссан. Буцаж шинэчилнэ үү.")
                }
                InlineNotice(tone: .info, systemImage: "checkmark.shield",
                             text: "Төлбөр зээлийн системд баталгаажсаны дараа таны хуваарьт тусгагдана.")
                if case .failed(let error) = model.submission {
                    submissionError(error)
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Шалгах")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isSubmitting)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Болих", action: onCancel).disabled(isSubmitting)
            }
        }
        .safeAreaInset(edge: .bottom) {
            AppButton(title: confirmTitle, systemImage: "lock.fill", isLoading: isSubmitting) {
                Task { await model.confirm() }
            }
            .disabled(model.amountToPay == nil)
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.vertical, AppSpacing.sm)
            .background(AppColors.background)
        }
    }

    private var confirmTitle: String {
        if case .failed = model.submission { return "Дахин оролдох" }
        return "Баталгаажуулж төлөх"
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: model.purpose.title)
            AmountView(value: model.amountToPay ?? 0, font: AppTypography.display)
        }
        .bentoCard(.featured)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            DetailRow(label: "Зээл", value: model.loan.productName)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Гэрээний дугаар", value: model.loan.contractNumber, monospaced: true)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Хүлээн авагч", value: model.options?.merchantName ?? "—")
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Төлбөрийн хэрэгсэл", value: model.selectedMethod?.title ?? "—")
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Шимтгэл", value: feeText)
        }
        .bentoCard()
    }

    private var feeText: String {
        guard let fee = model.selectedMethod?.fee, fee > 0 else { return "Шимтгэлгүй" }
        return MoneyFormat.amount(fee, hidden: hideBalances)
    }

    private func submissionError(_ error: RepositoryError) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            InlineNotice(tone: .danger, systemImage: "exclamationmark.triangle.fill", text: error.message)
            Text("Дахин оролдоход ижил хүсэлт илгээгдэх тул төлбөр давхар хийгдэхгүй.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
            Text("Лавлах код: \(error.reference)")
                .font(AppTypography.caption.monospaced())
                .foregroundStyle(AppColors.textSecondary)
                .textSelection(.enabled)
        }
        .sensoryFeedback(.error, trigger: error)
    }
}
