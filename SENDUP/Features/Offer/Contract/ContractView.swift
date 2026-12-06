import SwiftUI

/// Гэрээ — read the contract, give the required acknowledgements, sign with a one-time code
/// (FR-100 … FR-105, AC-06).
struct ContractView: View {
    @State private var viewModel: ContractViewModel
    let offer: LoanOffer
    let onSigned: (SignedContract) -> Void
    let onClose: () -> Void

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    init(repository: any OfferRepository, offer: LoanOffer, acceptance: OfferAcceptance,
         onSigned: @escaping (SignedContract) -> Void, onClose: @escaping () -> Void) {
        _viewModel = State(initialValue: ContractViewModel(repository: repository, contractID: acceptance.contractID))
        self.offer = offer
        self.onSigned = onSigned
        self.onClose = onClose
    }

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Гэрээ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Хаах", systemImage: "xmark", action: onClose)
            }
            if let contract = viewModel.contract {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: contract.plainText, subject: Text(contract.title)) {
                        Label("Гэрээ хуваалцах", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .task { await viewModel.load() }
        .sheet(isPresented: sheetBinding) {
            SigningSheet(viewModel: viewModel, offer: offer)
        }
        .onChange(of: viewModel.signedContract) { _, signed in
            if let signed { onSigned(signed) }
        }
    }

    private var sheetBinding: Binding<Bool> {
        Binding(get: { viewModel.isSheetPresented && viewModel.signedContract == nil },
                set: { if !$0 { viewModel.cancelSigning() } })
    }

    // MARK: Phases

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            contractBody(MockOfferRepository.sampleContract(for: offer))
                .skeleton(true)
        case .loaded(let contract):
            contractBody(contract)
        case .failed(let error):
            ErrorStateView(message: error.message, reference: error.reference,
                           isRetrying: viewModel.isRetrying) {
                Task { await viewModel.retry() }
            }
            .bentoCard()
            .padding(.top, AppSpacing.xl)
        }
    }

    private func contractBody(_ contract: LoanContract) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            summary(contract)
            OfferNotice(tone: .info, systemImage: "doc.text",
                        title: "Гэрээг анхааралтай уншина уу",
                        message: "Гарын үсэг зурахын өмнө гэрээг эцэс хүртэл уншина уу. Асуух зүйл байвал бидэнтэй холбогдоно уу.")
            document(contract)
            readStatus
            consents(contract)
            signAction
        }
    }

    private func summary(_ contract: LoanContract) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(contract.title)
                .font(AppTypography.heroTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            OfferInfoRow(label: "Гэрээний дугаар", value: contract.number)
            OfferInfoRow(label: "Үндэслэл", value: "Саналын \(contract.offerVersion)-р хувилбар")
            OfferInfoRow(label: "Зээлийн дүн", value: MoneyFormat.amount(offer.principal, hidden: hideBalances))
            OfferInfoRow(label: "Нийт төлөх дүн", value: MoneyFormat.amount(offer.cost.totalRepayable, hidden: hideBalances))
        }
        .bentoCard(.featured)
    }

    private func document(_ contract: LoanContract) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            ForEach(contract.sections) { section in
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(section.heading)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(AppColors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(section.body)
                        .font(AppTypography.body)
                        .foregroundStyle(AppColors.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            // End-of-document marker: seeing it means the customer scrolled through the text.
            Text("— Гэрээний төгсгөл —")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
                .frame(maxWidth: .infinity)
                .onScrollVisibilityChange(threshold: 0.9) { visible in
                    if visible { viewModel.markReachedEnd() }
                }
        }
        .bentoCard()
    }

    @ViewBuilder private var readStatus: some View {
        if viewModel.gate.documentRead {
            Label("Гэрээг уншсан", systemImage: "checkmark.circle.fill")
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.success.text)
                .padding(.vertical, AppSpacing.xs)
        } else {
            // Fallback when scroll detection did not fire (e.g. assistive navigation).
            AppButton(title: "Гэрээг уншиж танилцсан", systemImage: "checkmark", variant: .secondary) {
                viewModel.confirmRead()
            }
            .accessibilityHint("Гэрээг бүрэн уншсан гэдгээ баталгаажуулна")
        }
    }

    private func consents(_ contract: LoanContract) -> some View {
        let enabled = viewModel.gate.documentRead
        let required = contract.consents.filter(\.isRequired)
        let optional = contract.consents.filter { !$0.isRequired }
        return VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                BentoCardHeader(title: "Зөвшөөрөл", systemImage: "checkmark.shield")
                ForEach(required) { consent in
                    ConsentCheckboxRow(text: consent.text, isOn: viewModel.gate.accepted.contains(consent.id),
                                       isRequired: true, isEnabled: enabled) {
                        viewModel.toggleConsent(consent.id)
                    }
                }
            }
            .bentoCard()

            // FR-102: marketing consent is separate and never blocks signing.
            if !optional.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    BentoCardHeader(title: "Нэмэлт")
                    ForEach(optional) { consent in
                        ConsentCheckboxRow(text: consent.text, isOn: viewModel.gate.accepted.contains(consent.id),
                                           isRequired: false, isEnabled: enabled) {
                            viewModel.toggleConsent(consent.id)
                        }
                    }
                }
                .bentoCard()
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.gate.accepted)
    }

    private var signAction: some View {
        VStack(spacing: AppSpacing.xs) {
            AppButton(title: "Гарын үсэг зурах", systemImage: "signature",
                      isLoading: viewModel.step == .requestingCode) {
                Task { await viewModel.beginSigning() }
            }
            .disabled(!viewModel.gate.canSign)
            if let reason = viewModel.gate.blockingReason {
                Text(reason)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, AppSpacing.sm)
    }
}

/// Гэрээнд гарын үсэг зурлаа — backend-verified signature (FR-104, FR-106).
struct ContractSignedView: View {
    let offer: LoanOffer
    let signed: SignedContract
    let onContinue: () -> Void
    let onClose: () -> Void

    @State private var showingDownloadNotice = false
    @State private var appeared = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                OfferResultHeader(systemImage: "checkmark.seal.fill", tone: .success,
                                  title: "Гэрээ баталгаажлаа",
                                  message: "Та зээлийн гэрээнд амжилттай гарын үсэг зурлаа. Одоо мөнгө хүлээн авах дансаа сонгоно уу.")
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    OfferInfoRow(label: "Гэрээний дугаар", value: signed.number)
                    OfferInfoRow(label: "Гарын үсэг зурсан", value: OfferDateText.dateTime(signed.signedAt))
                    OfferInfoRow(label: "Зээлийн дүн", value: MoneyFormat.amount(offer.principal, hidden: hideBalances))
                }
                .bentoCard()

                BentoRow {
                    ShareLink(item: "\(offer.productName) · Гэрээ \(signed.number)") {
                        Label("Хуваалцах", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.app(.secondary))
                    Button {
                        showingDownloadNotice = true
                    } label: {
                        Label("PDF татах", systemImage: "arrow.down.doc")
                    }
                    .buttonStyle(.app(.secondary))
                }
                Text("Гарын үсэг зурсан гэрээг Зээл хэсгээс хүссэн үедээ үзэх боломжтой.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)

                AppButton(title: "Олголт руу үргэлжлүүлэх", systemImage: "arrow.right", action: onContinue)
                    .padding(.top, AppSpacing.sm)
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Гэрээ")
        .navigationBarTitleDisplayMode(.inline)
        // A signed contract can't be un-signed; there is nothing to go back to.
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Хаах", systemImage: "xmark", action: onClose)
            }
        }
        .onAppear { appeared = true }
        .sensoryFeedback(.success, trigger: appeared) { _, new in new }
        .alert("Удахгүй", isPresented: $showingDownloadNotice) {
            Button("Ойлголоо", role: .cancel) {}
        } message: {
            Text("Гарын үсэгтэй гэрээний PDF файлыг татах боломж API холболтын дараа нэмэгдэнэ.")
        }
    }
}

#Preview("Contract") {
    let offer = MockOfferRepository.sampleOffer(expiresAt: nil)
    NavigationStack {
        ContractView(repository: MockOfferRepository(latency: .zero, stage: .contract),
                     offer: offer,
                     acceptance: OfferAcceptance(offerID: offer.id, offerVersion: offer.version,
                                                 contractID: "contract-7731", acceptedAt: .now),
                     onSigned: { _ in }, onClose: {})
    }
}

#Preview("Signed") {
    NavigationStack {
        ContractSignedView(offer: MockOfferRepository.sampleOffer(expiresAt: nil),
                           signed: SignedContract(contractID: "contract-7731", number: "ЗГ-2026/0812", signedAt: .now),
                           onContinue: {}, onClose: {})
    }
}
