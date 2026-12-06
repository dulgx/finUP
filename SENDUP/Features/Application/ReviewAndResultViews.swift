import SwiftUI

// MARK: - Review & submit (FR-065, FR-064, AC-04)

struct ReviewStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        let errors = viewModel.visibleErrors(for: .review)
        let draft = viewModel.draft
        ApplicationStepScaffold(step: .review, position: viewModel.position(of: .review),
                                isOffline: viewModel.isOffline,
                                primaryTitle: viewModel.submitError == nil ? "Хүсэлт илгээх" : "Дахин илгээх",
                                primarySystemImage: "paperplane.fill",
                                isPrimaryLoading: viewModel.isSubmitting,
                                footnote: "Хүсэлт илгээх нь зээл олгох шийдвэр биш. Шийдвэрийг шалгасны дараа мэдэгдэнэ.",
                                onPrimary: { Task { await viewModel.submit() } },
                                onClose: onClose) {
            if let error = viewModel.submitError {
                ErrorStateView(title: "Хүсэлт илгээгдсэнгүй", message: error.message, reference: error.reference)
                    .bentoCard(background: AppColors.danger.tint)
            }
            loanCard(draft)
            personalCard(draft, errors: errors)
            incomeCard(draft)
            consentCard(draft)
            Toggle(isOn: $viewModel.draft.declarationAccepted) {
                Text("Миний оруулсан мэдээлэл үнэн зөв болохыг баталж байна.")
            }
            .toggleStyle(.appCheckbox(hasError: errors[.declaration] != nil))
            .padding(.horizontal, AppSpacing.xxs)
            if errors.keys.contains(where: { $0 != .declaration }) {
                InputMessage(error: "Зарим мэдээлэл дутуу байна. \"Засах\" товчоор нөхөж оруулна уу.")
            }
            InputMessage(error: errors[.declaration])
        }
        .disabled(viewModel.isSubmitting)
    }

    private func loanCard(_ draft: ApplicationDraft) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            EditableSectionHeader(title: "Зээл", systemImage: "banknote") { viewModel.edit(.calculator) }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                AmountView(value: draft.amount, font: AppTypography.display)
                Text("\(draft.product?.name ?? "") · \(draft.termMonths) сар")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
            }
            if let estimate = viewModel.estimate {
                VStack(spacing: AppSpacing.xs) {
                    BreakdownRow(label: "Эхний сарын төлөлт", value: estimate.firstPayment)
                    BreakdownRow(label: "Нийт хүү", value: estimate.totalInterest)
                    BreakdownRow(label: "Нийт төлөх дүн", value: estimate.totalRepayment, emphasized: true)
                }
                StatusBadge(status: AmountProvenance.estimated.badge)
            }
            EstimateDisclaimer()
        }
        .bentoCard(.featured)
    }

    private func personalCard(_ draft: ApplicationDraft, errors: [ApplicationField: String]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            EditableSectionHeader(title: "Хувийн мэдээлэл", systemImage: "person") { viewModel.edit(.identity) }
            SummaryRow(label: "Овог, нэр", value: "\(draft.lastName) \(draft.firstName)")
            SummaryRow(label: "Регистр", value: draft.registerNumber)
            SummaryRow(label: "Утас", value: draft.phone)
            HStack {
                Text("Иргэний үнэмлэх")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                Spacer()
                if draft.identity?.status == .verified {
                    StatusBadge(status: .init(label: "Баталгаажсан", systemImage: "checkmark.seal.fill", tone: .success))
                } else if draft.identity?.status == .pending {
                    StatusBadge(ApplicationStatus.verificationPending)
                } else {
                    StatusBadge(status: .init(label: "Баталгаажаагүй", systemImage: "exclamationmark.circle.fill", tone: .warning))
                }
            }
            .accessibilityElement(children: .combine)
        }
        .bentoCard()
    }

    private func incomeCard(_ draft: ApplicationDraft) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            EditableSectionHeader(title: "Орлого", systemImage: "briefcase") { viewModel.edit(.income) }
            SummaryRow(label: "Эх үүсвэр", value: draft.incomeSource?.title ?? "—")
            if draft.incomeSource?.requiresEmployer == true {
                SummaryRow(label: "Байгууллага", value: draft.employer)
            }
            SummaryRow(label: "Сарын орлого",
                       value: draft.monthlyIncome.map { MoneyFormat.amount($0, hidden: hideBalances) } ?? "—")
                .monospacedDigit()
        }
        .bentoCard()
    }

    private func consentCard(_ draft: ApplicationDraft) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            EditableSectionHeader(title: "Зөвшөөрөл", systemImage: "checkmark.shield") { viewModel.edit(.consent) }
            ForEach(viewModel.consentDocuments) { document in
                let accepted = draft.acceptedConsents[document.kind] != nil
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xs) {
                    Image(systemName: accepted ? "checkmark.circle.fill" : "minus.circle")
                        .foregroundStyle(accepted ? AppColors.success.text : AppColors.textSecondary)
                        .accessibilityHidden(true)
                    Text(document.title)
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textPrimary)
                    Spacer()
                    Text(accepted ? "Зөвшөөрсөн" : "Зөвшөөрөөгүй")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .bentoCard()
    }
}

// MARK: - Submitted (FR-066)

struct ApplicationReceiptView: View {
    let receipt: ApplicationReceipt
    let onTrack: () -> Void
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let summary = receipt.summary
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 56, weight: .semibold))
                        .foregroundStyle(AppColors.success.text)
                        .symbolEffect(.bounce, value: reduceMotion ? false : appeared)
                        .accessibilityHidden(true)
                    Text("Хүсэлт илгээгдлээ")
                        .font(AppTypography.heroTitle)
                        .foregroundStyle(AppColors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(summary.nextStep ?? "Бид таны хүсэлтийг шалгаж, шийдвэрийг мэдэгдэнэ.")
                        .font(AppTypography.body)
                        .foregroundStyle(AppColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, AppSpacing.md)

                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    HStack {
                        BentoCardHeader(title: "Хүсэлтийн дугаар", systemImage: "number")
                        Spacer()
                        StatusBadge(summary.status)
                    }
                    Text(summary.reference)
                        .font(AppTypography.sectionTitle.monospaced())
                        .foregroundStyle(AppColors.textPrimary)
                        .textSelection(.enabled)
                        .accessibilityLabel("Хүсэлтийн дугаар \(summary.reference)")
                    Divider().overlay(AppColors.hairline)
                    SummaryRow(label: "Илгээсэн", value: AsOfLabel.format(receipt.submittedAt))
                    SummaryRow(label: "Бүтээгдэхүүн", value: summary.productName)
                    HStack {
                        Text("Хүссэн дүн")
                            .font(AppTypography.supporting)
                            .foregroundStyle(AppColors.textSecondary)
                        Spacer()
                        AmountView(value: summary.requestedAmount, font: AppTypography.body.weight(.semibold))
                            .fixedSize()
                    }
                    SummaryRow(label: "Хугацаа", value: "\(summary.termMonths) сар")
                }
                .bentoCard(.featured)

                NoticeCard(tone: .info, systemImage: "info.circle.fill",
                           title: "Энэ бол зээлийн шийдвэр биш",
                           message: "Хүсэлт батлагдвал эцсийн хүү, шимтгэл, төлөлтийн хуваарьтай зээлийн санал танд ирнэ.")

                AppButton(title: "Хүсэлтийн явц харах", systemImage: "list.bullet.clipboard", variant: .secondary,
                          action: onTrack)
                AppButton(title: "Дуусгах", action: onDone)
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationBarBackButtonHidden(true)
        .navigationTitle("Илгээгдлээ")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear { appeared = true }
    }
}

// MARK: - Tracking (FR-084 – FR-090)

/// Status and milestones of one application. Usable outside the flow (e.g. from Home) inside any
/// `NavigationStack`.
struct ApplicationTrackingView: View {
    @State private var viewModel: ApplicationTrackingViewModel
    var now: Date = .now

    init(repository: any ApplicationRepository, applicationID: String) {
        _viewModel = State(initialValue: ApplicationTrackingViewModel(repository: repository,
                                                                      applicationID: applicationID))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                switch viewModel.phase {
                case .loading:
                    ProgressView("Уншиж байна")
                        .frame(maxWidth: .infinity)
                        .padding(.top, AppSpacing.huge)
                case .failed(let error):
                    ErrorStateView(message: error.message, reference: error.reference,
                                   isRetrying: viewModel.isRetrying) { Task { await viewModel.retry() } }
                        .bentoCard()
                case .loaded(let detail):
                    loaded(detail)
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Хүсэлтийн явц")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await viewModel.refresh() }
        .task { await viewModel.load() }
    }

    @ViewBuilder private func loaded(_ detail: ApplicationDetail) -> some View {
        let summary = detail.summary
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                BentoCardHeader(title: "Зээлийн хүсэлт", systemImage: "doc.text")
                Spacer()
                StatusBadge(summary.status)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                AmountView(value: summary.requestedAmount, font: AppTypography.display)
                Text("\(summary.productName) · \(summary.termMonths) сар")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
            }
            if let nextStep = summary.nextStep {
                Text(nextStep)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Text("Хүсэлтийн дугаар: \(summary.reference)")
                    .font(AppTypography.caption.monospaced())
                    .foregroundStyle(AppColors.textSecondary)
                    .textSelection(.enabled)
                Spacer()
                AsOfLabel(date: detail.asOf)
            }
        }
        .bentoCard(.featured)

        VStack(alignment: .leading, spacing: 0) {
            BentoCardHeader(title: "Явц")
                .padding(.bottom, AppSpacing.sm)
            let milestones = detail.milestones.isEmpty ? Self.fallbackMilestones(for: summary) : detail.milestones
            ForEach(Array(milestones.enumerated()), id: \.element.id) { offset, milestone in
                MilestoneRow(milestone: milestone, isLast: offset == milestones.count - 1, now: now)
            }
        }
        .bentoCard()
    }

    /// When the backend returns no milestones, derive positions from the status alone (no dates).
    static func fallbackMilestones(for summary: ApplicationSummary) -> [ApplicationMilestone] {
        let current = ApplicationProgress.stage(for: summary.status)
        return ApplicationMilestone.Stage.allCases.map { stage in
            let state: ApplicationMilestone.State =
                stage.rawValue < current.rawValue ? .done : stage == current ? .current : .upcoming
            return ApplicationMilestone(stage: stage, state: state, date: stage == current ? summary.updatedAt : nil)
        }
    }
}

private struct MilestoneRow: View {
    let milestone: ApplicationMilestone
    let isLast: Bool
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            VStack(spacing: 0) {
                Image(systemName: icon)
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: AppIconSize.lg, height: AppIconSize.lg)
                if !isLast {
                    Rectangle()
                        .fill(milestone.state == .done ? AppColors.primaryFill : AppColors.hairline)
                        .frame(width: 2)
                        .frame(minHeight: AppSpacing.lg)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(milestone.stage.title)
                    .font(milestone.state == .current ? AppTypography.cardTitle : AppTypography.body)
                    .foregroundStyle(milestone.state == .upcoming ? AppColors.textSecondary : AppColors.textPrimary)
                if let date = milestone.date {
                    Text(AsOfLabel.format(date, now: now))
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        .monospacedDigit()
                }
            }
            .padding(.bottom, isLast ? 0 : AppSpacing.md)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var icon: String {
        switch milestone.state {
        case .done:      "checkmark.circle.fill"
        case .current:   "circle.inset.filled"
        case .upcoming:  "circle"
        case .attention: "exclamationmark.circle.fill"
        }
    }

    private var iconColor: Color {
        switch milestone.state {
        case .done:      AppColors.success.text
        case .current:   AppColors.primaryText
        case .upcoming:  AppColors.hairline
        case .attention: AppColors.warning.text
        }
    }

    private var accessibilityText: String {
        let state = switch milestone.state {
        case .done:      "дууссан"
        case .current:   "одоо явагдаж байна"
        case .upcoming:  "удахгүй"
        case .attention: "анхаарах шаардлагатай"
        }
        let date = milestone.date.map { ", \(AsOfLabel.format($0, now: now))" } ?? ""
        return "\(milestone.stage.title): \(state)\(date)"
    }
}

// MARK: - Previews

#Preview("Receipt · light") {
    NavigationStack {
        ApplicationReceiptView(receipt: .preview, onTrack: {}, onDone: {})
    }
}

#Preview("Receipt · dark") {
    NavigationStack {
        ApplicationReceiptView(receipt: .preview, onTrack: {}, onDone: {})
    }
    .preferredColorScheme(.dark)
}

private extension ApplicationReceipt {
    static let preview = ApplicationReceipt(
        summary: ApplicationSummary(id: "app-4813", reference: "SND-2026-004813", productName: "Хэрэглээний зээл",
                                    requestedAmount: 5_000_000, termMonths: 12, status: .submitted, updatedAt: .now,
                                    nextStep: "Бид таны хүсэлтийг шалгаж эхэлнэ. Ихэвчлэн 1 ажлын өдөр шаардагдана."),
        submittedAt: .now)
}
