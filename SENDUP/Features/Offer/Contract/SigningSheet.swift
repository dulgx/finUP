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

            Text("Кодыг хэнд ч бүү хэлээрэй. SENDUP-ийн ажилтан танаас код асуухгүй.")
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

/// Six-cell one-time-code input. A single real `TextField` (numeric keypad,
/// `.oneTimeCode` autofill, paste) sits on top of the cells with clear text, so VoiceOver
/// and the keyboard interact with a normal field while the cells show the digits.
private struct OTPCodeField: View {
    @Binding var code: String
    let length: Int
    var hasError = false
    var isDisabled = false

    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            cells
            TextField("", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .focused($focused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .disabled(isDisabled)
                .accessibilityLabel("Баталгаажуулах код")
                .accessibilityValue(code.isEmpty ? "Хоосон" : "\(code.count) / \(length) орон: \(code.map(String.init).joined(separator: " "))")
                .accessibilityHint(hasError ? "Код буруу байна, дахин оруулна уу" : "\(length) оронтой код")
        }
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { focused = true }
        .onChange(of: isDisabled) { _, disabled in if !disabled { focused = true } }
    }

    private var cells: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach(0..<length, id: \.self) { index in
                let digit = index < code.count ? String(code[code.index(code.startIndex, offsetBy: index)]) : ""
                let isCurrent = focused && index == min(code.count, length - 1)
                Text(digit)
                    .font(AppTypography.pageTitle)
                    .monospacedDigit()
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(AppColors.surface, in: AppRadius.shape(AppRadius.control))
                    .overlay {
                        AppRadius.shape(AppRadius.control)
                            .strokeBorder(borderColor(isCurrent: isCurrent), lineWidth: isCurrent || hasError ? 2 : 1)
                    }
                    .animation(reduceMotion ? nil : AppMotion.micro, value: isCurrent)
            }
        }
        .opacity(isDisabled ? 0.6 : 1)
        .accessibilityHidden(true)
    }

    private func borderColor(isCurrent: Bool) -> Color {
        if hasError { return AppColors.danger.text }
        return isCurrent ? AppColors.primaryFill : AppColors.hairline
    }
}
