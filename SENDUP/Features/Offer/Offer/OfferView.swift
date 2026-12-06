import SwiftUI

/// Зээлийн санал — final offer and full cost disclosure (FR-091 … FR-099, AC-05).
/// Every value is backend-confirmed (§6.4); all material terms are on this screen itself (§8).
struct OfferView: View {
    let viewModel: OfferViewModel
    let onAccepted: (LoanOffer, OfferAcceptance) -> Void
    let onClose: () -> Void

    @State private var confirmingAccept = false
    @State private var confirmingDecline = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Зээлийн санал")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Хаах", systemImage: "xmark", action: onClose)
                    .accessibilityLabel("Хаах")
            }
            ToolbarItem(placement: .topBarTrailing) { DiscreetModeToggle() }
        }
        .task { await viewModel.load() }
        .sensoryFeedback(.warning, trigger: confirmingDecline) { _, new in new }
        .sensoryFeedback(.error, trigger: viewModel.actionFailure) { _, new in new != nil }
    }

    // MARK: Phases

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            offerBody(MockOfferRepository.sampleOffer(expiresAt: nil))
                .skeleton(true)
        case .loaded(let offer):
            offerBody(offer)
        case .failed(let error):
            ErrorStateView(message: error.message, reference: error.reference,
                           isRetrying: viewModel.isRetrying) {
                Task { await viewModel.retry() }
            }
            .bentoCard()
            .padding(.top, AppSpacing.xl)
        case .declined:
            VStack(spacing: AppSpacing.cardGap) {
                OfferResultHeader(systemImage: "xmark.circle", tone: .neutral,
                                  title: "Саналаас татгалзлаа",
                                  message: "Таны шийдвэрийг бүртгэлээ. Хүссэн үедээ шинэ зээлийн хүсэлт гаргах боломжтой.")
                AppButton(title: "Хаах", variant: .secondary, action: onClose)
            }
            .padding(.top, AppSpacing.xl)
        }
    }

    private func offerBody(_ offer: LoanOffer) -> some View {
        let cost = offer.cost
        return VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            header(offer)
            if let expiresAt = offer.expiresAt {
                OfferExpiryBanner(expiresAt: expiresAt)
            }
            hero(offer, cost)
            BentoRow {
                OfferTermTile(label: "Хугацаа", value: "\(offer.termMonths) сар",
                              caption: offer.repaymentMethod.label)
                OfferTermTile(label: "Сарын хүү", value: OfferMath.percentText(offer.monthlyRatePercent),
                              caption: "Нэрлэсэн хүү")
            }
            BentoRow {
                OfferTermTile(label: "Бодит өртөг", value: OfferMath.percentText(offer.effectiveAnnualRatePercent),
                              caption: "Жилийн, шимтгэл орсон")
                installmentTile(offer, cost)
            }
            if !cost.isConsistent {
                OfferNotice(tone: .danger, systemImage: "exclamationmark.octagon.fill",
                            title: "Саналын мэдээлэл зөрүүтэй байна",
                            message: "Төлөлтийн хуваарь зээлийн дүнтэй таарахгүй байгаа тул саналыг хүлээн авах боломжгүй. Бидэнтэй холбогдоно уу.")
            }
            costBreakdown(offer, cost)
            sectionTitle("Төлөлтийн хуваарь", count: offer.schedule.count)
            InstallmentTimeline(installments: offer.schedule)
            materialTerms(offer)
            Text("Та саналын \(offer.version)-р хувилбарыг хүлээн авна. Нөхцөл өөрчлөгдвөл танаас дахин зөвшөөрөл авна.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            actions(offer, cost)
        }
    }

    // MARK: Sections

    private func header(_ offer: LoanOffer) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(offer.productName)
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: AppSpacing.xs)
                StatusBadge(ApplicationStatus.approved)
            }
            Text("Хүсэлт \(offer.applicationReference) · Хувилбар \(offer.version)")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
                .monospacedDigit()
        }
        .padding(.vertical, AppSpacing.xs)
    }

    private func hero(_ offer: LoanOffer, _ cost: OfferCostSummary) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: "Батлагдсан зээлийн дүн", systemImage: "checkmark.seal")
            AmountView(value: offer.principal, provenance: .confirmed, font: AppTypography.display)
            if cost.upfrontFees > 0 {
                Text("Шимтгэл хасаад таны дансанд \(MoneyFormat.amount(cost.netDisbursed, hidden: hideBalances)) шилжинэ.")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Шимтгэл хасаад таны дансанд \(MoneyFormat.spoken(cost.netDisbursed, hidden: hideBalances)) шилжинэ.")
            }
        }
        .bentoCard(.featured)
    }

    private func installmentTile(_ offer: LoanOffer, _ cost: OfferCostSummary) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: "Сарын төлөлт")
            if cost.hasEqualInstallments {
                AmountView(value: cost.largestInstallment)
            } else {
                Text("\(MoneyFormat.amount(cost.smallestInstallment, hidden: hideBalances)) – \(MoneyFormat.amount(cost.largestInstallment, hidden: hideBalances))")
                    .financialFont(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let first = offer.firstPaymentDate {
                Text("Эхний төлөлт \(DueCountdown.dateText(first))")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .bentoCard()
        .accessibilityElement(children: .combine)
    }

    /// FR-092: principal, interest, fees, and total — before acceptance (§14.2).
    private func costBreakdown(_ offer: LoanOffer, _ cost: OfferCostSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BentoCardHeader(title: "Нийт өртөг", systemImage: "list.bullet.rectangle")
                .padding(.bottom, AppSpacing.xs)
            OfferAmountRow(label: "Үндсэн зээл", value: cost.principal)
            OfferAmountRow(label: "Нийт хүү", value: cost.totalInterest)
            ForEach(offer.fees) { fee in
                OfferAmountRow(label: fee.name, value: fee.amount,
                               detail: fee.timing == .deductedAtDisbursement
                                   ? "Олгохдоо зээлийн дүнгээс хасна" : "Төлөлт дээр нэмэгдэнэ")
            }
            Divider().overlay(AppColors.hairline).padding(.vertical, AppSpacing.xs)
            OfferAmountRow(label: "Нийт төлөх дүн", value: cost.totalRepayable,
                           detail: "\(offer.termMonths) төлөлтийн нийлбэр", emphasized: true)
            OfferAmountRow(label: "Зээлийн нийт өртөг", value: cost.totalCost, detail: "Хүү ба шимтгэл")
            OfferAmountRow(label: "Дансанд орох дүн", value: cost.netDisbursed)
        }
        .bentoCard()
    }

    private func materialTerms(_ offer: LoanOffer) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Анхаарах нөхцөл", systemImage: "doc.text.magnifyingglass")
            ForEach(offer.materialTerms) { term in
                HStack(alignment: .top, spacing: AppSpacing.sm) {
                    Image(systemName: term.systemImage)
                        .font(.system(size: AppIconSize.md))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(width: AppIconSize.lg)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(term.title)
                            .font(AppTypography.body.weight(.semibold))
                            .foregroundStyle(AppColors.textPrimary)
                        Text(term.body)
                            .font(AppTypography.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .bentoCard()
    }

    private func sectionTitle(_ title: String, count: Int) -> some View {
        Text("\(title) (\(count))")
            .font(AppTypography.sectionTitle)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.top, AppSpacing.sm)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Actions

    private func actions(_ offer: LoanOffer, _ cost: OfferCostSummary) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let expired = !OfferExpiry.isAcceptable(expiresAt: offer.expiresAt, now: context.date)
            VStack(spacing: AppSpacing.sm) {
                failureNotice(expired: expired)

                if let acceptance = viewModel.acceptance {
                    AppButton(title: "Гэрээ рүү үргэлжлүүлэх", systemImage: "arrow.right") {
                        onAccepted(offer, acceptance)
                    }
                } else if expired {
                    OfferNotice(tone: .neutral, systemImage: "clock.badge.xmark",
                                title: "Саналын хугацаа дууссан",
                                message: "Энэ саналыг хүлээн авах боломжгүй. Шинэ санал авахын тулд бидэнтэй холбогдоно уу.")
                    AppButton(title: "Хаах", variant: .secondary, action: onClose)
                } else {
                    AppButton(title: "Санал хүлээн авах", systemImage: "checkmark",
                              isLoading: viewModel.action == .accepting) {
                        confirmingAccept = true
                    }
                    .disabled(!viewModel.canAccept(now: context.date) && viewModel.action != .accepting)
                    AppButton(title: "Татгалзах", variant: .tertiary, isLoading: viewModel.action == .declining) {
                        confirmingDecline = true
                    }
                    .disabled(viewModel.action == .accepting)
                }
            }
            .padding(.top, AppSpacing.sm)
        }
        .alert("Саналыг хүлээн авах уу?", isPresented: $confirmingAccept) {
            Button("Хүлээн авах") {
                Task {
                    if let acceptance = await viewModel.accept() { onAccepted(offer, acceptance) }
                }
            }
            Button("Болих", role: .cancel) {}
        } message: {
            Text("\(MoneyFormat.amount(offer.principal, hidden: hideBalances)), \(offer.termMonths) сар. "
                 + "Нийт төлөх дүн \(MoneyFormat.amount(cost.totalRepayable, hidden: hideBalances)). "
                 + "Дараагийн алхамд гэрээгээ уншиж, гарын үсэг зурна.")
        }
        .confirmationDialog("Саналаас татгалзах уу?", isPresented: $confirmingDecline, titleVisibility: .visible) {
            Button("Татгалзах", role: .destructive) {
                Task { await viewModel.decline() }
            }
            Button("Болих", role: .cancel) {}
        } message: {
            Text("Татгалзсан саналыг сэргээх боломжгүй. Дахин зээл авах бол шинэ хүсэлт гаргана.")
        }
    }

    @ViewBuilder private func failureNotice(expired: Bool) -> some View {
        switch viewModel.actionFailure {
        case .expired where !expired:
            // Server says expired even though the local clock disagrees — trust the server.
            OfferNotice(tone: .neutral, systemImage: "clock.badge.xmark", title: "Саналын хугацаа дууссан",
                        message: "Энэ саналыг хүлээн авах боломжгүй. Шинэ санал авахын тулд бидэнтэй холбогдоно уу.")
        case .changed:
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                OfferNotice(tone: .info, systemImage: "arrow.triangle.2.circlepath",
                            title: "Санал шинэчлэгдсэн",
                            message: "Нөхцөл өөрчлөгдсөн тул шинэ саналыг дахин хянаж, хүлээн авна уу.")
                AppButton(title: "Шинэ саналыг харах", variant: .secondary) {
                    Task { await viewModel.reloadChangedOffer() }
                }
            }
        case .server(let error):
            OfferNotice(tone: .danger, systemImage: "exclamationmark.triangle.fill",
                        title: "Хүсэлт амжилтгүй боллоо",
                        message: "\(error.message)\nЛавлах код: \(error.reference)")
        case .expired, nil:
            EmptyView()
        }
    }
}

/// Live countdown to the offer deadline (FR-095). Ticks once per second; the tone turns
/// to warning in the last hour and neutral once expired.
struct OfferExpiryBanner: View {
    let expiresAt: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let urgency = OfferExpiry.urgency(expiresAt: expiresAt, now: context.date)
            let tone: StatusTone = switch urgency {
            case .normal: .info
            case .soon: .warning
            case .expired: .neutral
            }
            HStack(alignment: .center, spacing: AppSpacing.sm) {
                Image(systemName: urgency == .expired ? "clock.badge.xmark" : "hourglass")
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(tone.colors.text)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(OfferExpiry.countdownText(expiresAt: expiresAt, now: context.date))
                        .font(AppTypography.supporting.weight(.semibold))
                        .foregroundStyle(tone.colors.text)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(OfferExpiry.deadlineText(expiresAt: expiresAt))
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textPrimary)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .bentoCard(background: tone.colors.tint)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Саналын хугацаа: \(OfferExpiry.spokenCountdown(expiresAt: expiresAt, now: context.date)). "
                                + OfferExpiry.deadlineText(expiresAt: expiresAt))
        }
    }
}

#Preview("Offer") {
    NavigationStack {
        OfferView(viewModel: OfferViewModel(repository: MockOfferRepository(latency: .zero),
                                            applicationReference: "SND-2026-004812"),
                  onAccepted: { _, _ in }, onClose: {})
    }
}

#Preview("Expiring soon · Dark") {
    NavigationStack {
        OfferView(viewModel: OfferViewModel(repository: MockOfferRepository(scenario: .expiringSoon, latency: .zero),
                                            applicationReference: "SND-2026-004812"),
                  onAccepted: { _, _ in }, onClose: {})
    }
    .preferredColorScheme(.dark)
}
