import SwiftUI

// MARK: - Step 4: processing and result (FR-138 … FR-143, AC-08, AC-10)

struct RepaymentStatusView: View {
    let model: RepaymentFlowModel
    let onFinish: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false
    @State private var bankAppMissing: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                if let intent = model.intent, let phase = model.phase {
                    hero(phase, intent: intent)
                    actionDetail(phase, intent: intent)
                    receipt(intent)
                    if let lastChecked = model.lastChecked {
                        AsOfLabel(date: lastChecked)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
            .animation(AppMotion.resolved(AppMotion.standard, reduceMotion: reduceMotion), value: model.phase)
        }
        .background(AppColors.background)
        .navigationTitle("Төлбөрийн төлөв")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom) { actions }
        .task { await model.pollUntilSettled() }
        .onChange(of: scenePhase) { _, newPhase in
            // Back from the bank app: ask the backend, never assume (FR-141).
            if newPhase == .active, case .requiresAction = model.phase {
                Task { await model.checkNow() }
            }
        }
        .sensoryFeedback(.success, trigger: model.phase?.showsPaid == true) { _, paid in paid }
        .sensoryFeedback(.error, trigger: model.phase?.allowsNewAttempt == true) { _, failed in failed }
        .alert("Апп нээгдсэнгүй", isPresented: Binding(get: { bankAppMissing != nil },
                                                      set: { if !$0 { bankAppMissing = nil } })) {
            Button("Ойлголоо", role: .cancel) {}
        } message: {
            Text("\(bankAppMissing ?? "Банкны") апп энэ төхөөрөмж дээр олдсонгүй. Өөр банк сонгох эсвэл дансаар шилжүүлнэ үү.")
        }
    }

    // MARK: Hero

    @ViewBuilder private func hero(_ phase: PaymentPhase, intent: PaymentIntent) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .center, spacing: AppSpacing.sm) {
                heroIcon(phase)
                Spacer()
                StatusBadge(intent.status)
            }
            Text(title(phase))
                .font(AppTypography.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            AmountView(value: intent.amount, font: AppTypography.display)
            Text(message(phase, intent: intent))
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .bentoCard(.featured, background: heroBackground(phase))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func heroIcon(_ phase: PaymentPhase) -> some View {
        switch phase {
        case .processing:
            ProgressView().controlSize(.large).frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
        case .succeeded:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: AppIconSize.xl * 1.5))
                .foregroundStyle(AppColors.success.text)
                .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? false : phase.showsPaid)
                .accessibilityHidden(true)
        default:
            Image(systemName: icon(phase))
                .font(.system(size: AppIconSize.xl * 1.5))
                .foregroundStyle(tone(phase).colors.text)
                .accessibilityHidden(true)
        }
    }

    private func title(_ phase: PaymentPhase) -> String {
        switch phase {
        case .processing:                  model.isDelayed ? "Хариу удаж байна" : "Төлбөр боловсруулж байна"
        case .requiresAction(.openBankApp): "Банкны аппаар баталгаажуулна уу"
        case .requiresAction(.transfer):    "Дансаар шилжүүлнэ үү"
        case .succeeded:                   "Төлбөр амжилттай"
        case .failed(.expired):            "Төлбөрийн хугацаа дууссан"
        case .failed:                      "Төлбөр амжилтгүй"
        case .reversed:                    "Төлбөр буцаагдсан"
        case .unresolved:                  "Төлөв тодорхойгүй"
        }
    }

    private func message(_ phase: PaymentPhase, intent: PaymentIntent) -> String {
        switch phase {
        case .processing:
            model.isDelayed
                ? "Банкнаас хариу ирээгүй байна. Төлбөр давхар хийгдэхээс сэргийлж дахин төлөх шаардлагагүй — түр хүлээгээд шалгана уу."
                : "Зээлийн систем баталгаажуулмагц таны хуваарьт тусгагдана. Энэ цонхыг хаасан ч бид мэдэгдэл илгээнэ."
        case .requiresAction(.openBankApp):
            "Банкаа сонгоод аппаараа төлбөрөө баталгаажуулна уу. Буцаж ирэхэд бид төлөвийг автоматаар шалгана."
        case .requiresAction(.transfer):
            "Доорх данс руу шилжүүлж, гүйлгээний утга дээр лавлах дугаараа бичнэ үү."
        case .succeeded:
            "Зээлийн систем төлбөрийг баталгаажууллаа."
        case .failed, .reversed:
            intent.statusMessage ?? "Таны данснаас мөнгө хасагдаагүй."
        case .unresolved:
            "Төлбөрийн төлөвийг тодорхойлж чадсангүй. Дахин төлөхийн өмнө шалгана уу эсвэл лавлах дугаараар холбогдоно уу."
        }
    }

    private func icon(_ phase: PaymentPhase) -> String {
        switch phase {
        case .requiresAction(.openBankApp): "iphone.and.arrow.forward"
        case .requiresAction(.transfer):    "building.columns.fill"
        case .failed:                       "exclamationmark.circle.fill"
        case .reversed:                     "arrow.uturn.backward.circle.fill"
        default:                            "questionmark.circle.fill"
        }
    }

    private func tone(_ phase: PaymentPhase) -> StatusTone {
        switch phase {
        case .processing, .requiresAction: .info
        case .succeeded:                   .success
        case .failed:                      .danger
        case .reversed:                    .warning
        case .unresolved:                  .neutral
        }
    }

    private func heroBackground(_ phase: PaymentPhase) -> Color {
        switch phase {
        case .succeeded: AppColors.success.tint
        case .failed:    AppColors.danger.tint
        default:         AppColors.surface
        }
    }

    // MARK: Customer action

    @ViewBuilder private func actionDetail(_ phase: PaymentPhase, intent: PaymentIntent) -> some View {
        if case .requiresAction(let action) = phase {
            switch action {
            case .openBankApp(let links):
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    BentoCardHeader(title: "Банкаа сонгоно уу")
                    ForEach(links) { link in
                        AppButton(title: link.name, systemImage: "arrow.up.forward.app", variant: .secondary) {
                            openURL(link.url) { accepted in
                                if !accepted { bankAppMissing = link.name }
                            }
                        }
                    }
                }
                .bentoCard()
            case .transfer(let details):
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    BentoCardHeader(title: "Шилжүүлэх данс")
                    CopyableValueRow(label: "Банк", value: details.bankName)
                    Divider().overlay(AppColors.hairline)
                    CopyableValueRow(label: "Дансны дугаар", value: details.accountNumber,
                                     copyValue: details.accountNumber.filter { !$0.isWhitespace })
                    Divider().overlay(AppColors.hairline)
                    CopyableValueRow(label: "Хүлээн авагч", value: details.accountName)
                    Divider().overlay(AppColors.hairline)
                    CopyableValueRow(label: "Гүйлгээний утга", value: details.reference)
                    InlineNotice(tone: .warning, systemImage: "exclamationmark.triangle.fill",
                                 text: "Гүйлгээний утга дээр \(details.reference) дугаарыг заавал бичнэ үү. Үгүй бол төлбөр таны зээлд автоматаар тусахгүй.")
                }
                .bentoCard()
            }
        }
    }

    // MARK: Receipt (FR-140)

    private func receipt(_ intent: PaymentIntent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BentoCardHeader(title: intent.status.isConfirmedPaid ? "Баримт" : "Төлбөрийн мэдээлэл")
                .padding(.bottom, AppSpacing.xs)
            CopyableValueRow(label: "Лавлах дугаар", value: intent.reference)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Огноо", value: RepaymentDateFormat.dateTime(intent.createdAt))
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Төлбөрийн төрөл", value: intent.purpose.title)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Төлбөрийн хэрэгсэл", value: intent.methodTitle)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Гэрээ", value: intent.loanContractNumber, monospaced: true)
            Divider().overlay(AppColors.hairline)
            DetailRow(label: "Шимтгэл",
                      value: intent.fee > 0 ? MoneyFormat.amount(intent.fee, hidden: hideBalances) : "Шимтгэлгүй")
        }
        .bentoCard()
    }

    // MARK: Actions

    @ViewBuilder private var actions: some View {
        VStack(spacing: AppSpacing.xs) {
            switch model.phase ?? .unresolved {
            case .requiresAction(let action):
                AppButton(title: action.isTransfer ? "Шилжүүлсэн, шалгах" : "Төлбөрөө шалгах",
                          systemImage: "arrow.clockwise", isLoading: model.isChecking) {
                    Task { await model.checkNow() }
                }
                AppButton(title: "Дараа нь", variant: .tertiary, action: onFinish)
            case .processing:
                if model.isDelayed {
                    AppButton(title: "Дахин шалгах", systemImage: "arrow.clockwise", isLoading: model.isChecking) {
                        Task { await model.checkNow() }
                    }
                }
                AppButton(title: "Хаах", variant: model.isDelayed ? .tertiary : .secondary, action: onFinish)
            case .failed:
                AppButton(title: "Дахин оролдох", systemImage: "arrow.clockwise") { model.startNewAttempt() }
                AppButton(title: "Хаах", variant: .tertiary, action: onFinish)
            case .unresolved:
                AppButton(title: "Дахин шалгах", systemImage: "arrow.clockwise", isLoading: model.isChecking) {
                    Task { await model.checkNow() }
                }
                AppButton(title: "Хаах", variant: .tertiary, action: onFinish)
            default:
                AppButton(title: "Дуусгах", action: onFinish)
            }
        }
        .padding(.horizontal, AppSpacing.screenMargin)
        .padding(.vertical, AppSpacing.sm)
        .background(AppColors.background)
    }
}

private extension PaymentNextAction {
    var isTransfer: Bool {
        if case .transfer = self { return true }
        return false
    }
}

// MARK: - Previews

@MainActor
private func previewFlow(outcome: MockPaymentOutcome) -> some View {
    let loan = try! MockDashboardRepository(scenario: .activeLoan).snapshot().loans[0]
    let model = RepaymentFlowModel(loan: loan,
                                   repository: MockPaymentRepository(outcome: outcome, latency: .milliseconds(400)),
                                   pollPolicy: PaymentPollPolicy(interval: .seconds(1), maxAttempts: 3))
    return RepaymentFlow(model: model) { _ in }
}

#Preview("Flow — succeeds") { previewFlow(outcome: .succeeds) }
#Preview("Flow — fails") { previewFlow(outcome: .fails) }
#Preview("Flow — timeout on submit") { previewFlow(outcome: .timeoutOnSubmit) }
#Preview("Flow — stays processing") { previewFlow(outcome: .staysProcessing) }
