import SwiftUI

/// Phone → code → consents → passcode → Face ID (journey §8.1).
struct SignInFlowView: View {
    @State private var model: SignInFlowModel

    init(model: SignInFlowModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack(path: $model.path) {
            PhoneEntryStep(model: model)
                .navigationDestination(for: SignInFlowModel.Step.self) { step in
                    switch step {
                    case .code:            CodeStep(model: model)
                    case .consents:        ConsentsStep(model: model)
                    case .createPasscode:  CreatePasscodeStep(model: model)
                    case .confirmPasscode: ConfirmPasscodeStep(model: model)
                    case .biometrics:      BiometricsStep(model: model)
                    }
                }
        }
        .tint(AppColors.primaryText)
    }
}

/// Scrollable column with the action pinned at the bottom, above the keyboard.
private struct AuthStepLayout<Content: View, Footer: View>: View {
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.xl) { content }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.top, AppSpacing.md)
        }
        .scrollDismissesKeyboard(.never)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.xs) { footer }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.vertical, AppSpacing.sm)
                .background(AppColors.background)
        }
        .background(AppColors.background)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Phone (FR-010, FR-011)

private struct PhoneEntryStep: View {
    @Bindable var model: SignInFlowModel
    @FocusState private var focused: Bool
    /// What the field shows. A computed `Binding` is not enough: when a rejected character leaves
    /// the model unchanged, SwiftUI never re-reads it and the stray character stays on screen.
    @State private var text = ""

    var body: some View {
        AuthStepLayout {
            FinUPWordmark()
            AuthHeader(kicker: "Нэвтрэх · Бүртгүүлэх",
                       title: "Утасны дугаараа оруулна уу",
                       message: "Бид SMS-ээр 6 оронтой код илгээнэ. Шинэ болон бүртгэлтэй хэрэглэгч хоёулаа эндээс эхэлнэ.")
            InputFieldLayout(label: "Утасны дугаар", error: model.phoneError) {
                HStack(spacing: AppSpacing.sm) {
                    Text("+976")
                        .font(AppTypography.body.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                    Rectangle().fill(AppColors.hairline).frame(width: 1, height: 24)
                    TextField("9911 2233", text: $text)
                        .font(AppTypography.body.weight(.semibold).monospacedDigit())
                        .keyboardType(.numberPad)
                        .textContentType(.telephoneNumber)
                        .focused($focused)
                        .accessibilityLabel("Утасны дугаар, +976")
                }
                .inputChrome(.resolve(isFocused: focused, hasError: model.phoneError != nil,
                                      isDisabled: model.isRequestingCode))
            }
        } footer: {
            AppButton(title: model.isRequestingCode ? "Код илгээж байна" : "Код авах",
                      systemImage: "arrow.right", isLoading: model.isRequestingCode) {
                Task { await model.submitPhone() }
            }
            .disabled(!model.canRequestCode)
            Text("Үргэлжлүүлснээр та SMS код хүлээн авахыг зөвшөөрч байна.")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .onAppear {
            text = PhoneNumber.formatted(model.phone)
            focused = true
        }
        .onChange(of: text) { _, new in
            model.updatePhone(new)
            let shown = PhoneNumber.formatted(model.phone)
            if shown != new { text = shown }
        }
    }
}

// MARK: - Code (FR-012 … FR-015)

private struct CodeStep: View {
    @Bindable var model: SignInFlowModel

    var body: some View {
        AuthStepLayout {
            AuthHeader(kicker: model.isNewCustomer ? "Бүртгүүлэх" : "Нэвтрэх",
                       title: "Кодоо оруулна уу",
                       message: "\(model.challenge?.maskedPhone ?? "Таны утас") дугаарт илгээсэн \(model.codeLength) оронтой кодыг оруулна уу.")
            switch model.codeFailure {
            case .locked:
                InlineNotice(tone: .danger, systemImage: "lock.fill",
                             text: "Код олон удаа буруу оруулсан тул энэ дугаарыг түр хаалаа. 30 минутын дараа дахин оролдоно уу.")
            case .server(let error):
                ErrorStateView(title: "Код шалгаж чадсангүй", message: error.message, reference: error.reference,
                               retryTitle: "Шинэ код авах") { Task { await model.requestCode() } }
                    .bentoCard()
            case nil:
                codeEntry
            }
        } footer: {
            if model.codeFailure == nil {
                AppButton(title: model.isVerifying ? "Шалгаж байна" : "Баталгаажуулах",
                          systemImage: "checkmark", isLoading: model.isVerifying) {
                    Task { await model.submitCode() }
                }
                .disabled(!OTPCode.isComplete(model.code, length: model.codeLength) && !model.isVerifying)
            }
            AppButton(title: "Дугаар солих", systemImage: "pencil", variant: .tertiary) { model.editPhone() }
        }
        .navigationBarBackButtonHidden(model.isVerifying)
        .sensoryFeedback(.error, trigger: model.codeError) { _, new in new != nil }
    }

    @ViewBuilder private var codeEntry: some View {
        OTPCodeField(code: Binding(get: { model.code }, set: { model.updateCode($0) }),
                     length: model.codeLength, hasError: model.codeError != nil, isDisabled: model.isVerifying)
            .onChange(of: model.code) { _, code in
                if OTPCode.isComplete(code, length: model.codeLength) { Task { await model.submitCode() } }
            }
        if let error = model.codeError {
            Label(error, systemImage: "exclamationmark.circle.fill")
                .font(AppTypography.footnote.weight(.semibold))
                .foregroundStyle(AppColors.danger.text)
        }
        if let challenge = model.challenge {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let timer = ResendTimer(availableAt: challenge.resendAvailableAt)
                AppButton(title: timer.label(at: context.date), systemImage: "arrow.clockwise",
                          variant: .tertiary, fullWidth: false) {
                    Task { await model.requestCode() }
                }
                .disabled(!timer.canResend(at: context.date) || model.isVerifying || model.isRequestingCode)
            }
        }
        Text("Кодыг хэнд ч бүү хэлээрэй. FinUP-ын ажилтан танаас код асуухгүй.")
            .font(AppTypography.footnote)
            .foregroundStyle(AppColors.textSecondary)
        #if DEBUG
        Text("Туршилтын код: \(MockAuthRepository.validCode) · Бүртгэлтэй дугаар: \(MockAuthRepository.existingPhone)")
            .font(AppTypography.caption.monospaced())
            .foregroundStyle(AppColors.textSecondary)
        #endif
    }
}

// MARK: - Consents (FR-032 … FR-034)

private struct ConsentsStep: View {
    @Bindable var model: SignInFlowModel
    @State private var openDocument: RequiredConsent?

    var body: some View {
        AuthStepLayout {
            AuthHeader(kicker: "Алхам 2 / 3", title: "Нөхцөлүүдтэй танилцана уу",
                       message: "Үргэлжлүүлэхийн тулд доорх баримт бичиг бүрийг уншиж, зөвшөөрнө үү.")
            ForEach(model.consents) { consent in
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(consent.title)
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(AppColors.textPrimary)
                        Spacer()
                        Text("v\(consent.version)")
                            .font(AppTypography.caption.monospaced())
                            .foregroundStyle(AppColors.textSecondary)
                    }
                    Text(consent.summary)
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    AppButton(title: "Бүтнээр унших", systemImage: "doc.text", variant: .tertiary,
                              fullWidth: false) { openDocument = consent }
                    Toggle(isOn: Binding(get: { model.acceptedConsentIDs.contains(consent.id) },
                                         set: { _ in model.toggleConsent(consent.id) })) {
                        Text("Би танилцаж, зөвшөөрч байна")
                    }
                    .toggleStyle(.appCheckbox)
                }
                .bentoCard()
            }
        } footer: {
            if !model.allConsentsAccepted {
                Text("Бүх баримт бичгийг зөвшөөрсний дараа үргэлжлүүлнэ.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
            AppButton(title: "Зөвшөөрөөд үргэлжлүүлэх", systemImage: "arrow.right",
                      isLoading: model.isAcceptingConsents) {
                Task { await model.submitConsents() }
            }
            .disabled(!model.allConsentsAccepted)
        }
        .navigationBarBackButtonHidden()
        .sheet(item: $openDocument) { LegalDocumentSheet(document: $0) }
        .alert("Хадгалж чадсангүй",
               isPresented: Binding(get: { model.consentError != nil }, set: { if !$0 { model.dismissConsentError() } }),
               presenting: model.consentError) { _ in
            Button("Дахин оролдох") { Task { await model.submitConsents() } }
            Button("Хаах", role: .cancel) {}
        } message: { error in
            Text("\(error.message)\nЛавлах дугаар: \(error.reference)")
        }
    }
}

// MARK: - Passcode

private struct PasscodeStepLayout: View {
    let kicker: String
    let title: String
    let message: String
    let value: Binding<String>
    let error: String?
    let shakes: Int

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            AuthHeader(kicker: kicker, title: title, message: message)
            Spacer(minLength: 0)
            VStack(spacing: AppSpacing.sm) {
                PasscodeDots(count: value.wrappedValue.count, hasError: error != nil, shakes: shakes)
                Text(error ?? " ")
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.danger.text)
                    .multilineTextAlignment(.center)
                    .accessibilityHidden(error == nil)
            }
            PasscodePad(value: value)
        }
        .padding(.horizontal, AppSpacing.screenMargin)
        .padding(.vertical, AppSpacing.md)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppColors.background)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CreatePasscodeStep: View {
    @Bindable var model: SignInFlowModel
    @State private var shakes = 0

    var body: some View {
        PasscodeStepLayout(kicker: model.isNewCustomer ? "Алхам 3 / 3" : "Энэ төхөөрөмж",
                           title: "Нууц код үүсгэнэ үү",
                           message: "Апп-аа нээхэд ашиглах 4 оронтой код. Картын PIN кодоос өөр код сонгоорой.",
                           value: Binding(get: { model.newPasscode }, set: { model.enterNewPasscode($0) }),
                           error: model.passcodeError, shakes: shakes)
            .navigationBarBackButtonHidden()
            .onChange(of: model.passcodeError) { _, error in if error != nil { shakes += 1 } }
            .sensoryFeedback(.error, trigger: shakes)
    }
}

private struct ConfirmPasscodeStep: View {
    @Bindable var model: SignInFlowModel

    var body: some View {
        PasscodeStepLayout(kicker: "Баталгаажуулах", title: "Нууц кодоо давтана уу",
                           message: "Саяны оруулсан 4 оронтой кодоо дахин оруулна уу.",
                           value: Binding(get: { model.confirmation }, set: { model.enterConfirmation($0) }),
                           error: nil, shakes: 0)
    }
}

// MARK: - Face ID (FR-019)

private struct BiometricsStep: View {
    @Bindable var model: SignInFlowModel

    var body: some View {
        let title = model.biometricKind?.title ?? "Face ID"
        AuthStepLayout {
            Image(systemName: model.biometricKind?.systemImage ?? "faceid")
                .font(.system(size: 72, weight: .medium))
                .foregroundStyle(AppColors.textOnPrimary)
                .frame(width: 140, height: 140)
                .background(AppColors.mint, in: Circle())
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.xl)
                .accessibilityHidden(true)
            AuthHeader(kicker: "Хурдан нэвтрэлт", title: "\(title) ашиглах уу?",
                       message: "Дараагийн удаа нууц код оруулалгүй \(title)-ээр нээнэ. Профайл хэсгээс хүссэн үедээ унтрааж болно.")
        } footer: {
            AppButton(title: "\(title) идэвхжүүлэх", systemImage: model.biometricKind?.systemImage ?? "faceid") {
                Task { await model.enableBiometrics() }
            }
            AppButton(title: "Дараа", variant: .tertiary) { model.finish(enableBiometrics: false) }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview {
    let session = SessionStore(auth: MockAuthRepository(latency: .zero), secure: InMemorySecureStore(),
                               defaults: UserDefaults(suiteName: "preview.signin")!)
    SignInFlowView(model: SignInFlowModel(auth: MockAuthRepository(latency: .zero), session: session,
                                          biometrics: .fixed(.available(.faceID))))
}
