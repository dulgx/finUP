import SwiftUI

/// Олголт — choose the receiving account, confirm, and track the transfer (FR-108 … FR-114, AC-07).
struct DisbursementView: View {
    @State private var viewModel: DisbursementViewModel
    let offer: LoanOffer
    let signed: SignedContract
    /// Called with `true` only after the backend confirmed the disbursement.
    let onFinish: (Bool) -> Void

    @State private var confirming = false
    @State private var showingReceiptNotice = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    init(repository: any OfferRepository, offer: LoanOffer, signed: SignedContract,
         pollInterval: Duration = .seconds(2), onFinish: @escaping (Bool) -> Void) {
        _viewModel = State(initialValue: DisbursementViewModel(
            repository: repository, contractID: signed.contractID,
            amount: offer.cost.netDisbursed, pollInterval: pollInterval))
        self.offer = offer
        self.signed = signed
        self.onFinish = onFinish
    }

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Олголт")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.phase != .selecting && viewModel.phase != .loadingAccounts)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Хаах", systemImage: "xmark") {
                    onFinish(viewModel.disbursement?.status.isConfirmedSuccess == true)
                }
            }
        }
        .task { await viewModel.loadAccounts() }
        .task(id: viewModel.disbursement?.id) { await viewModel.track() }
        .sensoryFeedback(.success, trigger: viewModel.disbursement?.status) { _, new in new == .disbursed }
        .sensoryFeedback(.error, trigger: viewModel.disbursement?.status) { _, new in new == .failed }
        .alert("Удахгүй", isPresented: $showingReceiptNotice) {
            Button("Ойлголоо", role: .cancel) {}
        } message: {
            Text("Олголтын баримтыг татах боломж API холболтын дараа нэмэгдэнэ.")
        }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loadingAccounts:
            selection(accounts: MockOfferRepository.accounts)
                .skeleton(true)
        case .accountsFailed(let error):
            ErrorStateView(message: error.message, reference: error.reference,
                           isRetrying: viewModel.isRetrying) {
                Task { await viewModel.retryAccounts() }
            }
            .bentoCard()
            .padding(.top, AppSpacing.xl)
        case .selecting, .submitting:
            selection(accounts: viewModel.accounts)
        case .tracking(let disbursement):
            tracking(disbursement)
        }
    }

    // MARK: Selection (FR-108, FR-109)

    private func selection(accounts: [BankAccount]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Мөнгө хүлээн авах данс")
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Зөвхөн таны нэр дээрх баталгаажсан данс руу олгоно.")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .padding(.vertical, AppSpacing.xs)

            ForEach(accounts) { account in
                BankAccountOption(account: account, isSelected: account.id == viewModel.selectedAccountID) {
                    viewModel.select(account)
                }
            }
            .sensoryFeedback(.selection, trigger: viewModel.selectedAccountID)

            confirmationCard

            if let error = viewModel.startError {
                OfferNotice(tone: .danger, systemImage: "exclamationmark.triangle.fill",
                            title: "Хүсэлт илгээж чадсангүй",
                            message: "\(error.message) Мөнгө шилжээгүй. Дахин оролдоход давхар олголт үүсэхгүй.\nЛавлах код: \(error.reference)")
            }

            AppButton(title: viewModel.startError == nil ? "Зээл олгуулах" : "Дахин оролдох",
                      systemImage: "arrow.down.circle", isLoading: viewModel.phase == .submitting) {
                confirming = true
            }
            .disabled(viewModel.selectedAccount == nil && viewModel.phase != .submitting)
            if viewModel.selectedAccount == nil {
                Text("Хүлээн авах дансаа сонгоно уу.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .alert("Олголт хийх үү?", isPresented: $confirming, presenting: viewModel.selectedAccount) { _ in
            Button("Олгуулах") { Task { await viewModel.confirm() } }
            Button("Болих", role: .cancel) {}
        } message: { account in
            Text("\(MoneyFormat.amount(viewModel.amount, hidden: hideBalances)) таны \(account.bankName) \(account.maskedNumber) дансанд шилжинэ. Илгээсний дараа цуцлах боломжгүй.")
        }
    }

    /// FR-109: destination details shown before the customer confirms.
    private var confirmationCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: "Олгох дүн", systemImage: "checkmark.seal")
            AmountView(value: viewModel.amount, provenance: .confirmed, font: AppTypography.display)
            if let account = viewModel.selectedAccount {
                OfferInfoRow(label: "Хүлээн авах данс", value: "\(account.bankName) \(account.maskedNumber)")
                OfferInfoRow(label: "Данс эзэмшигч", value: account.holderName)
            }
            OfferInfoRow(label: "Гэрээ", value: signed.number)
            if offer.cost.upfrontFees > 0 {
                Text("Зээлийн дүн \(MoneyFormat.amount(offer.principal, hidden: hideBalances))-өөс олголтын шимтгэл \(MoneyFormat.amount(offer.cost.upfrontFees, hidden: hideBalances)) хасагдсан.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .bentoCard(.featured)
    }

    // MARK: Tracking (FR-110 … FR-112)

    @ViewBuilder private func tracking(_ disbursement: Disbursement) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            switch disbursement.status {
            case .disbursed:
                OfferResultHeader(systemImage: "checkmark.circle.fill", tone: .success,
                                  title: disbursement.status.title, message: disbursement.status.message)
            case .failed:
                OfferResultHeader(systemImage: "exclamationmark.circle.fill", tone: .danger,
                                  title: disbursement.status.title, message: disbursement.status.message)
            default:
                statusCard(disbursement)
            }

            if viewModel.isStatusStale && !disbursement.status.isTerminal {
                OfferNotice(tone: .warning, systemImage: "wifi.exclamationmark",
                            title: "Төлөв шинэчилж чадсангүй",
                            message: "Сүүлд мэдэгдсэн төлөвийг харуулж байна. Дахин шалгаж байна…")
            }

            details(disbursement)

            if disbursement.status == .failed, let reason = disbursement.failureReason {
                OfferNotice(tone: .danger, systemImage: "info.circle", title: "Шалтгаан", message: reason)
            }

            trackingActions(disbursement)
        }
        .padding(.top, AppSpacing.sm)
    }

    private func statusCard(_ disbursement: Disbursement) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                BentoCardHeader(title: "Олголтын төлөв")
                Spacer()
                StatusBadge(status: disbursement.status.badge)
            }
            Text(disbursement.status.title)
                .font(AppTypography.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
            Text(disbursement.status.message)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            DisbursementStepper(status: disbursement.status)
            AsOfLabel(date: disbursement.updatedAt)
        }
        .bentoCard(.featured)
        .accessibilityElement(children: .contain)
    }

    /// FR-111: amount, destination, timestamp, reference.
    private func details(_ disbursement: Disbursement) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                BentoCardHeader(title: "Дүн")
                Spacer()
                StatusBadge(status: disbursement.status.badge)
            }
            AmountView(value: disbursement.amount, font: AppTypography.metric)
            OfferInfoRow(label: "Хүлээн авах данс",
                         value: "\(disbursement.account.bankName) \(disbursement.account.maskedNumber)")
            if let completedAt = disbursement.completedAt, disbursement.status.isConfirmedSuccess {
                OfferInfoRow(label: "Шилжүүлсэн", value: OfferDateText.dateTime(completedAt))
            } else {
                OfferInfoRow(label: "Хүсэлт гаргасан", value: OfferDateText.dateTime(disbursement.requestedAt))
            }
            OfferInfoRow(label: "Лавлах дугаар", value: disbursement.reference, monospaced: true)
            OfferInfoRow(label: "Гэрээ", value: signed.number)
        }
        .bentoCard()
    }

    @ViewBuilder private func trackingActions(_ disbursement: Disbursement) -> some View {
        switch disbursement.status {
        case .disbursed:
            AppButton(title: "Миний зээл рүү", systemImage: "arrow.right") { onFinish(true) }
                .padding(.top, AppSpacing.sm)
            AppButton(title: "Баримт татах", systemImage: "arrow.down.doc", variant: .tertiary) {
                showingReceiptNotice = true
            }
        case .failed:
            if disbursement.retryAllowed {
                AppButton(title: "Дахин оролдох", systemImage: "arrow.clockwise",
                          isLoading: viewModel.phase == .submitting) {
                    Task { await viewModel.retryAfterFailure() }
                }
                .padding(.top, AppSpacing.sm)
                AppButton(title: "Өөр данс сонгох", variant: .secondary) { viewModel.changeAccount() }
            } else {
                Text("Дахин оролдох боломжгүй байна. Лавлах дугаараа хэлж бидэнтэй холбогдоно уу.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
            AppButton(title: "Хаах", variant: .tertiary) { onFinish(false) }
        default:
            Text("Энэ хуудсыг хаасан ч олголт үргэлжилнэ. Дууссан үед мэдэгдэл илгээнэ.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Selectable bank account card. Unverified accounts are shown but disabled with a reason (FR-108).
private struct BankAccountOption: View {
    let account: BankAccount
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "building.columns")
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                    .background(AppColors.primarySoft, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(account.bankName)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text("\(account.maskedNumber) · \(account.holderName)")
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                        .monospacedDigit()
                    if !account.isVerified {
                        StatusBadge(status: .init(label: "Баталгаажаагүй", systemImage: "exclamationmark.shield",
                                                  tone: .warning))
                    }
                }
                Spacer(minLength: AppSpacing.xs)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: AppIconSize.lg))
                    .foregroundStyle(isSelected ? AppColors.primaryText : AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!account.isVerified)
        .opacity(account.isVerified ? 1 : 0.6)
        .bentoCard(background: isSelected ? AppColors.primarySoft : AppColors.surface)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(account.bankName), \(account.maskedNumber), \(account.holderName)"
                            + (account.isVerified ? "" : ", баталгаажаагүй"))
        .accessibilityValue(isSelected ? "Сонгосон" : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Хүлээн авсан → Боловсруулж байна → Олгогдсон. Each step has an icon and a label.
private struct DisbursementStepper: View {
    let status: DisbursementStatus

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(DisbursementProgress.steps(for: status)) { step in
                HStack(spacing: AppSpacing.sm) {
                    icon(step.state)
                        .frame(width: AppIconSize.lg, height: AppIconSize.lg)
                        .accessibilityHidden(true)
                    Text(step.title)
                        .font(step.state == .current ? AppTypography.body.weight(.semibold) : AppTypography.body)
                        .foregroundStyle(step.state == .upcoming ? AppColors.textSecondary : AppColors.textPrimary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(label(step.state))
            }
        }
    }

    @ViewBuilder private func icon(_ state: DisbursementProgress.StepState) -> some View {
        switch state {
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(AppColors.success.text)
        case .current:
            ProgressView().controlSize(.small)
        case .upcoming:
            Image(systemName: "circle").foregroundStyle(AppColors.textSecondary)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(AppColors.danger.text)
        }
    }

    private func label(_ state: DisbursementProgress.StepState) -> String {
        switch state {
        case .done: "Дууссан"
        case .current: "Явагдаж байна"
        case .upcoming: "Хүлээгдэж байна"
        case .failed: "Амжилтгүй"
        }
    }
}

#Preview("Disbursement") {
    let repository = MockOfferRepository(latency: .milliseconds(400), stage: .disbursement)
    NavigationStack {
        DisbursementView(repository: repository, offer: repository.offer,
                         signed: SignedContract(contractID: "contract-7731", number: "ЗГ-2026/0812", signedAt: .now),
                         onFinish: { _ in })
    }
}
