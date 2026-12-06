import SwiftUI

/// OTP confirmation of the e-signature (FR-103 … FR-105).
/// The sheet itself is the confirmation step: it restates what is being signed.
struct SigningSheet: View {
    let viewModel: ContractViewModel
    let offer: LoanOffer

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    content
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.vertical, AppSpacing.md)
            }
            .background(AppColors.background)
            .navigationTitle("Гарын үсэг")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Болих") { viewModel.cancelSigning() }
                        .disabled(viewModel.step == .verifying)
                }
            }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(viewModel.step == .verifying || viewModel.step == .requestingCode)
        .sensoryFeedback(.error, trigger: viewModel.codeError) { _, new in new != nil }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.step {
        case .idle, .signed:
            EmptyView()
        case .requestingCode:
            VStack(spacing: AppSpacing.md) {
                ProgressView()
                Text("Код илгээж байна…")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.huge)
            .accessibilityElement(children: .combine)
        case .entering, .verifying:
            codeEntry
        case .failed(let failure):
            failureView(failure)
        }
    }

    private var codeEntry: some View {
        let verifying = viewModel.step == .verifying
        return VStack(alignment: .leading, spacing: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Баталгаажуулах код")
                    .font(AppTypography.pageTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("\(viewModel.challenge?.maskedPhone ?? "Таны утас") дугаарт илгээсэн \(viewModel.codeLength) оронтой кодыг оруулна уу.")
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // What the code confirms — restated so signing is never a surprise.
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                OfferInfoRow(label: "Зээлийн дүн", value: MoneyFormat.amount(offer.principal, hidden: hideBalances))
                OfferInfoRow(label: "Нийт төлөх дүн", value: MoneyFormat.amount(offer.cost.totalRepayable, hidden: hideBalances))
                OfferInfoRow(label: "Хугацаа", value: "\(offer.termMonths) сар")
            }
            .bentoCard()

            OTPCodeField(code: Binding(get: { viewModel.code }, set: { viewModel.updateCode($0) }),
                         length: viewModel.codeLength,
                         hasError: viewModel.codeError != nil,
                         isDisabled: verifying)
                .onChange(of: viewModel.code) { _, code in
                    if OTPCode.isComplete(code, length: viewModel.codeLength) {
                        Task { await viewModel.submitCode() }
                    }
                }

            if let error = viewModel.codeError {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.danger.text)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            if let timer = viewModel.resendTimer {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    AppButton(title: timer.label(at: context.date), systemImage: "arrow.clockwise",
                              variant: .tertiary) {
                        Task { await viewModel.requestCode() }
                    }
                    .disabled(!timer.canResend(at: context.date) || verifying)
                }
            }

            AppButton(title: verifying ? "Баталгаажуулж байна" : "Гарын үсэг зурах",
                      systemImage: "signature", isLoading: verifying) {
                Task { await viewModel.submitCode() }
            }
            .disabled(!OTPCode.isComplete(viewModel.code, length: viewModel.codeLength) && !verifying)

            Text("Кодыг хэнд ч бүү хэлээрэй. FinUP-ын ажилтан танаас код асуухгүй.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)

            #if DEBUG
            Text("Туршилтын код: \(MockOfferRepository.validCode)")
                .font(AppTypography.caption.monospaced())
                .foregroundStyle(AppColors.textSecondary)
            #endif
        }
    }

    @ViewBuilder private func failureView(_ failure: ContractViewModel.SigningFailure) -> some View {
        switch failure {
        case .locked:
            VStack(spacing: AppSpacing.md) {
                OfferResultHeader(systemImage: "lock.fill", tone: .danger,
                                  title: "Түр хаагдсан",
                                  message: "Код олон удаа буруу оруулсан тул гарын үсэг зурах боломжийг түр хаалаа. 30 минутын дараа дахин оролдох эсвэл бидэнтэй холбогдоно уу. Гэрээнд гарын үсэг зураагүй тул зээл олгогдохгүй.")
                AppButton(title: "Хаах", variant: .secondary) { viewModel.cancelSigning() }
            }
        case .codeRequest(let error):
            ErrorStateView(title: "Код илгээж чадсангүй", message: error.message, reference: error.reference,
                           retryTitle: "Дахин илгээх") {
                Task { await viewModel.requestCode() }
            }
            .bentoCard()
        case .server(let error):
            ErrorStateView(title: "Гарын үсэг баталгаажсангүй", message: error.message, reference: error.reference,
                           retryTitle: "Шинэ код авах") {
                Task { await viewModel.requestCode() }
            }
            .bentoCard()
        }
    }
}
