import SwiftUI

/// Unlocks the stored session with the passcode or Face ID (FR-019, FR-178).
/// "Forgot passcode" ends the local session so the customer verifies the phone again (FR-020).
struct LockScreenView: View {
    let session: SessionStore
    var biometrics: BiometricClient = .system

    @AppStorage(ProfileStorageKey.biometricSignIn) private var biometricSignIn = false
    @State private var passcode = ""
    @State private var error: String?
    @State private var shakes = 0
    @State private var isChecking = false
    @State private var confirmsReset = false
    @State private var didAutoPrompt = false

    private var biometricKind: BiometricKind? {
        guard biometricSignIn, case .available(let kind) = biometrics.availability() else { return nil }
        return kind
    }

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            VStack(spacing: AppSpacing.md) {
                FinUPWordmark(size: 24)
                Text(greeting)
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Нууц кодоо оруулна уу")
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .padding(.top, AppSpacing.xxl)

            VStack(spacing: AppSpacing.sm) {
                if isChecking || session.isUnlocking {
                    ProgressView().frame(height: 16)
                } else {
                    PasscodeDots(count: passcode.count, hasError: error != nil, shakes: shakes)
                }
                Text(error ?? " ")
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.danger.text)
                    .multilineTextAlignment(.center)
                    .accessibilityHidden(error == nil)
            }

            Spacer(minLength: 0)

            PasscodePad(value: $passcode, isDisabled: isChecking || session.isUnlocking,
                        biometricSymbol: biometricKind?.systemImage,
                        biometricLabel: biometricKind.map { "\($0.title)-ээр нээх" },
                        onBiometric: biometricKind == nil ? nil : { Task { await promptBiometrics() } })

            Button("Нууц кодоо мартсан уу?") { confirmsReset = true }
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(minHeight: AppHitTarget.minimum)
        }
        .padding(.horizontal, AppSpacing.screenMargin)
        .padding(.bottom, AppSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .onChange(of: passcode) { _, value in
            if !value.isEmpty { error = nil }
            if value.count == Passcode.length { Task { await submit(value) } }
        }
        .sensoryFeedback(.error, trigger: shakes)
        .task {
            // Offer Face ID once on appear, like banking apps; the pad stays as the fallback.
            guard !didAutoPrompt, biometricKind != nil else { return }
            didAutoPrompt = true
            await promptBiometrics()
        }
        .confirmationDialog("Нууц кодоо шинэчлэх үү?", isPresented: $confirmsReset, titleVisibility: .visible) {
            Button("Утсаараа дахин нэвтрэх", role: .destructive) { Task { await session.signOut() } }
            Button("Болих", role: .cancel) {}
        } message: {
            Text("Энэ төхөөрөмжөөс гарч, утасны дугаараа SMS кодоор баталгаажуулаад шинэ нууц код үүсгэнэ.")
        }
    }

    private var greeting: String {
        if let name = session.customerFirstName { return "Сайн байна уу,\n\(name)" }
        return "Тавтай морил"
    }

    private func submit(_ value: String) async {
        isChecking = true
        defer { isChecking = false }
        switch await session.unlock(passcode: value) {
        case .unlocked, .signedOut:
            break
        case .wrongPasscode(let remaining):
            passcode = ""
            error = remaining == 1
                ? "Нууц код буруу. Дахин буруу оруулбал утсаараа дахин нэвтрэх шаардлагатай."
                : "Нууц код буруу. \(remaining) оролдлого үлдлээ."
            shakes += 1
        }
    }

    private func promptBiometrics() async {
        guard let kind = biometricKind else { return }
        if await biometrics.authenticate("\(kind.title)-ээр FinUP-ийг нээх") {
            _ = await session.unlockWithBiometrics()
        }
    }
}

/// Covers balances in the app switcher snapshot while the app is not active.
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            FinUPWordmark(size: 40)
        }
        .accessibilityHidden(true)
    }
}
