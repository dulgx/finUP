import SwiftUI

// MARK: - Consent (FR §7.4, FR-076; design-system §6.7 ConsentCard)

struct ConsentStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void

    var body: some View {
        let errors = viewModel.visibleErrors(for: .consent)
        ApplicationStepScaffold(step: .consent, position: viewModel.position(of: .consent),
                                isOffline: viewModel.isOffline, primaryTitle: "Үргэлжлүүлэх",
                                onPrimary: { viewModel.advance(from: .consent) }, onClose: onClose) {
            Text("Зөвшөөрөл бүрийг тусад нь уншиж, сонголтоо хийнэ үү. Шаардлагатай зөвшөөрөлгүйгээр хүсэлтийг шалгах боломжгүй.")
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(viewModel.consentDocuments) { document in
                ConsentCard(
                    document: document,
                    isAccepted: Binding(
                        get: { viewModel.draft.acceptedConsents[document.kind] != nil },
                        set: { viewModel.setConsent(document.kind, accepted: $0) }),
                    showsError: errors[.consents] != nil && document.isRequired
                        && viewModel.draft.acceptedConsents[document.kind] == nil)
            }
            InputMessage(error: errors[.consents])
        }
    }
}

struct ConsentCard: View {
    let document: ConsentDocument
    @Binding var isAccepted: Bool
    var showsError = false
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .top) {
                Text(document.title)
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                StatusBadge(status: document.isRequired
                    ? BadgeStatus(label: "Заавал", systemImage: "asterisk", tone: .info)
                    : BadgeStatus(label: "Сонголттой", systemImage: "circle.dashed", tone: .neutral))
            }
            Text(document.summary)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(document.body)
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Хувилбар \(document.version)")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
                .padding(.top, AppSpacing.xs)
            } label: {
                Text("Бүрэн эхийг унших")
                    .font(AppTypography.supporting.weight(.semibold))
                    .frame(minHeight: AppHitTarget.minimum, alignment: .leading)
            }
            .tint(AppColors.primaryText)
            Divider().overlay(AppColors.hairline)
            Toggle(isOn: $isAccepted) {
                Text("Зөвшөөрч байна")
            }
            .toggleStyle(.appCheckbox(hasError: showsError))
            .accessibilityLabel("\(document.title): зөвшөөрч байна")
        }
        .bentoCard()
        .overlay {
            if showsError {
                AppRadius.shape(AppRadius.card).strokeBorder(AppColors.danger.text, lineWidth: 1.5)
            }
        }
    }
}

// MARK: - Identity (FR §7.3, AC-02; design-system §6.7 IdentityVerificationCard, DocumentUploadCard)

struct IdentityStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void

    var body: some View {
        let errors = viewModel.visibleErrors(for: .identity)
        ApplicationStepScaffold(step: .identity, position: viewModel.position(of: .identity),
                                isOffline: viewModel.isOffline,
                                primaryTitle: viewModel.draft.isIdentityAccepted ? "Үргэлжлүүлэх" : "Баталгаажуулах",
                                isPrimaryLoading: viewModel.isVerifyingIdentity,
                                onPrimary: { Task { await viewModel.continueFromIdentity() } },
                                onClose: onClose) {
            personalCard(errors)
            documentsCard(errors)
            verificationStatus
        }
    }

    private func personalCard(_ errors: [ApplicationField: String]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Иргэний үнэмлэх дээрх мэдээлэл", systemImage: "person.text.rectangle")
            AppTextField(label: "Овог", text: $viewModel.draft.lastName, error: errors[.lastName],
                         contentType: .familyName, autocapitalization: .words)
            AppTextField(label: "Нэр", text: $viewModel.draft.firstName, error: errors[.firstName],
                         contentType: .givenName, autocapitalization: .words)
            AppTextField(label: "Регистрийн дугаар", text: $viewModel.draft.registerNumber,
                         placeholder: "УБ90010112",
                         helper: "2 үсэг, 8 оронтой тоо",
                         error: errors[.registerNumber],
                         autocapitalization: .characters,
                         trailingSystemImage: viewModel.draft.identity?.status == .verified ? "checkmark.seal.fill" : nil)
            AppTextField(label: "Утасны дугаар", text: .constant(viewModel.draft.phone),
                         helper: "Бүртгэлтэй, баталгаажсан дугаар", error: errors[.phone], isDisabled: true)
        }
        .bentoCard()
    }

    private func documentsCard(_ errors: [ApplicationField: String]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Иргэний үнэмлэхний зураг", systemImage: "camera")
            // FR-038: explain the camera's purpose before asking for it.
            Text("Камерыг зөвхөн иргэний үнэмлэхний зураг авахад ашиглана. Үнэмлэхээ гэрэлтэй газар, бүтнээр нь багтааж авна уу.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            BentoRow {
                ForEach(DocumentSide.allCases) { side in
                    DocumentCaptureTile(side: side,
                                        isCaptured: viewModel.draft.documentIDs[side] != nil,
                                        isUploading: viewModel.uploadingSides.contains(side)) {
                        Task { await viewModel.captureDocument(side) }
                    }
                }
            }
            #if DEBUG
            Text("Демо: камерын оронд жишээ зураг илгээнэ.")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
            #endif
            InputMessage(error: errors[.documents] ?? viewModel.uploadError)
        }
        .bentoCard()
    }

    @ViewBuilder private var verificationStatus: some View {
        if viewModel.isVerifyingIdentity {
            NoticeCard(tone: .info, systemImage: "hourglass", title: "Баталгаажуулж байна…",
                       message: "Хэдэн секунд хүлээнэ үү.")
        } else if let error = viewModel.identityError {
            NoticeCard(tone: .danger, systemImage: "exclamationmark.triangle.fill", title: "Баталгаажуулж чадсангүй",
                       message: "\(error.message) Лавлах код: \(error.reference)")
        } else if let identity = viewModel.draft.identity {
            switch identity.status {
            case .verified:
                NoticeCard(tone: .success, systemImage: "checkmark.seal.fill", title: "Иргэний үнэмлэх баталгаажлаа",
                           message: "Лавлах код: \(identity.reference)")
            case .pending:
                NoticeCard(tone: .info, systemImage: "hourglass", title: "Баталгаажуулалт хүлээгдэж байна",
                           message: "Та үргэлжлүүлж болно. Үр дүн гармагц мэдэгдэнэ.")
            case .failed(let reason):
                NoticeCard(tone: .danger, systemImage: "xmark.circle.fill", title: "Баталгаажсангүй",
                           message: "\(reason) Лавлах код: \(identity.reference)")
            }
        }
    }
}

/// One side of the ID card. Real camera / liveness integration comes from the approved provider (FR-025);
/// Phase 04 simulates the capture and uploads a placeholder.
struct DocumentCaptureTile: View {
    let side: DocumentSide
    let isCaptured: Bool
    let isUploading: Bool
    let onCapture: () -> Void

    var body: some View {
        Button(action: onCapture) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                ZStack {
                    AppRadius.shape(AppRadius.md)
                        .fill(isCaptured ? AppColors.success.tint : AppColors.background)
                    AppRadius.shape(AppRadius.md)
                        .strokeBorder(isCaptured ? AppColors.success.text : AppColors.hairline,
                                      style: StrokeStyle(lineWidth: 1.5, dash: isCaptured ? [] : [6, 4]))
                    if isUploading {
                        ProgressView()
                    } else {
                        Image(systemName: isCaptured ? "checkmark.circle.fill" : "camera.fill")
                            .font(.system(size: AppIconSize.xl))
                            .foregroundStyle(isCaptured ? AppColors.success.text : AppColors.primaryText)
                    }
                }
                .frame(height: 88)
                Text(side.title)
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Text(statusText)
                    .font(AppTypography.footnote)
                    .foregroundStyle(isCaptured ? AppColors.success.text : AppColors.primaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isUploading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Иргэний үнэмлэхний \(side.title.lowercased())")
        .accessibilityValue(statusText)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isCaptured ? "Дахин авах бол давхар товшино уу" : "Зураг авах")
        .sensoryFeedback(.success, trigger: isCaptured) { _, new in new }
    }

    private var statusText: String {
        if isUploading { return "Хуулж байна…" }
        return isCaptured ? "Авсан · Дахин авах" : "Зураг авах"
    }
}

// MARK: - Income (FR §7.8; design-system §6.7 IncomeVerificationCard)

struct IncomeStep: View {
    @Bindable var viewModel: LoanApplicationViewModel
    let onClose: () -> Void

    var body: some View {
        let errors = viewModel.visibleErrors(for: .income)
        ApplicationStepScaffold(step: .income, position: viewModel.position(of: .income),
                                isOffline: viewModel.isOffline, primaryTitle: "Үргэлжлүүлэх",
                                onPrimary: { viewModel.advance(from: .income) }, onClose: onClose) {
            Text("Зөвхөн зээлийн шийдвэрт шаардлагатай мэдээллийг асууна.")
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                AppRadioGroup(label: "Орлогын үндсэн эх үүсвэр", options: IncomeSource.allCases,
                              selection: $viewModel.draft.incomeSource, title: \.title,
                              error: errors[.incomeSource])
                if viewModel.draft.incomeSource?.requiresEmployer == true {
                    AppTextField(label: viewModel.draft.incomeSource == .business ? "Бизнесийн нэр" : "Ажил олгогч байгууллага",
                                 text: $viewModel.draft.employer, error: errors[.employer],
                                 contentType: .organizationName, autocapitalization: .words)
                }
                AppAmountField(label: "Сарын дундаж орлого", value: $viewModel.draft.monthlyIncome,
                               helper: "Татвар, шимтгэлийн дараах гарт авах дүн",
                               error: errors[.monthlyIncome])
            }
            .bentoCard()
            NoticeCard(tone: .info, systemImage: "lock.shield",
                       title: "Орлогын мэдээллийг шалгах",
                       message: "Таны зөвшөөрлийн дагуу орлогын мэдээллийг холбогдох эх сурвалжаас шалгаж болно.")
        }
        .animation(AppMotion.micro, value: viewModel.draft.incomeSource)
    }
}

#Preview("Identity · light") {
    NavigationStack {
        IdentityStep(viewModel: LoanApplicationViewModel(repository: MockApplicationRepository(latency: .zero),
                                                         product: MockDashboardRepository.products[0]),
                     onClose: {})
    }
}

#Preview("Income · dark") {
    NavigationStack {
        IncomeStep(viewModel: LoanApplicationViewModel(repository: MockApplicationRepository(latency: .zero),
                                                       product: MockDashboardRepository.products[0]),
                   onClose: {})
    }
    .preferredColorScheme(.dark)
}
