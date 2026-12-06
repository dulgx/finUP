import Foundation
import Observation

/// Phone → OTP → (consents) → passcode → (Face ID) — the new-customer and sign-in journey
/// (FR-010 … FR-019, journey §8.1, AC-01). One model for both: the backend decides from the number
/// whether this registers or signs in (FR-015), so the customer never picks the wrong path.
@MainActor
@Observable
final class SignInFlowModel {
    enum Step: Hashable {
        case code
        case consents
        case createPasscode
        case confirmPasscode
        case biometrics
    }

    enum CodeFailure: Hashable {
        /// Too many wrong codes (server lock).
        case locked
        case server(RepositoryError)
    }

    var path: [Step] = []

    // Phone
    var phone = "" { didSet { if phone != oldValue { phoneError = nil } } }
    private(set) var phoneError: String?
    private(set) var isRequestingCode = false

    // Code
    private(set) var challenge: OTPChallenge?
    private(set) var code = ""
    private(set) var codeError: String?
    private(set) var codeFailure: CodeFailure?
    private(set) var isVerifying = false

    // Consents
    private(set) var pendingSession: AuthSession?
    var acceptedConsentIDs: Set<String> = []
    private(set) var isAcceptingConsents = false
    private(set) var consentError: RepositoryError?

    // Passcode
    private(set) var newPasscode = ""
    private(set) var confirmation = ""
    private(set) var passcodeError: String?

    private let auth: any AuthRepository
    private let session: SessionStore
    private let biometrics: BiometricClient

    init(auth: any AuthRepository, session: SessionStore, biometrics: BiometricClient = .system) {
        self.auth = auth
        self.session = session
        self.biometrics = biometrics
    }

    var codeLength: Int { challenge?.codeLength ?? OTPCode.defaultLength }
    var isNewCustomer: Bool { challenge?.purpose == .registration }
    var consents: [RequiredConsent] { pendingSession?.pendingConsents ?? [] }
    var allConsentsAccepted: Bool { consents.allSatisfy { acceptedConsentIDs.contains($0.id) } }
    var canRequestCode: Bool { PhoneNumber.isSupportedMobile(phone) && !isRequestingCode }
    var biometricKind: BiometricKind? {
        if case .available(let kind) = biometrics.availability() { kind } else { nil }
    }

    // MARK: Phone → code (FR-010, FR-011)

    func updatePhone(_ raw: String) { phone = PhoneNumber.sanitize(raw) }

    func submitPhone() async {
        guard PhoneNumber.isSupportedMobile(phone) else {
            phoneError = "Монголын 8 оронтой гар утасны дугаар оруулна уу."
            return
        }
        guard await requestCode() else { return }
        path = [.code]
    }

    /// Also the resend action (FR-014). Returns false when no code was sent.
    @discardableResult
    func requestCode() async -> Bool {
        guard !isRequestingCode else { return false }
        isRequestingCode = true
        defer { isRequestingCode = false }
        do {
            challenge = try await auth.requestCode(phone: phone)
            code = ""
            codeError = nil
            codeFailure = nil
            return true
        } catch AuthFlowError.rateLimited(let retryAt) {
            let minutes = max(1, Int(retryAt.timeIntervalSinceNow / 60))
            let message = "Код хэт олон удаа хүссэн байна. \(minutes) минутын дараа дахин оролдоно уу."
            if path.isEmpty { phoneError = message } else { codeError = message }
        } catch AuthFlowError.unsupportedNumber {
            phoneError = "Энэ дугаараар бүртгүүлэх боломжгүй. Монголын гар утасны дугаар оруулна уу."
            path = []
        } catch {
            let failure = Self.repositoryError(error)
            if path.isEmpty { phoneError = failure.message } else { codeFailure = .server(failure) }
        }
        return false
    }

    // MARK: Code → session (FR-012, FR-013, AC-01)

    func updateCode(_ raw: String) {
        code = OTPCode.sanitize(raw, length: codeLength)
        if !code.isEmpty { codeError = nil }
    }

    func submitCode() async {
        guard let challenge, OTPCode.isComplete(code, length: codeLength), !isVerifying else { return }
        isVerifying = true
        defer { isVerifying = false }
        do {
            switch try await auth.verifyCode(challengeID: challenge.id, code: code) {
            case .verified(let verified):
                pendingSession = verified
                acceptedConsentIDs = []   // never preselected (FR-034)
                path.append(verified.pendingConsents.isEmpty ? .createPasscode : .consents)
            case .invalidCode(let remaining):
                code = ""
                codeError = OTPCode.invalidMessage(attemptsRemaining: remaining)
            case .codeExpired:
                code = ""
                codeError = "Кодын хугацаа дууссан. Шинэ код авна уу."
            case .locked:
                codeFailure = .locked
            }
        } catch {
            codeFailure = .server(Self.repositoryError(error))
        }
    }

    // MARK: Consents (FR-032 … FR-034)

    func toggleConsent(_ id: String) {
        if acceptedConsentIDs.contains(id) { acceptedConsentIDs.remove(id) } else { acceptedConsentIDs.insert(id) }
    }

    func submitConsents() async {
        guard let pendingSession, allConsentsAccepted, !isAcceptingConsents else { return }
        isAcceptingConsents = true
        defer { isAcceptingConsents = false }
        do {
            try await auth.acceptConsents(pendingSession.pendingConsents, session: pendingSession)
            self.pendingSession?.pendingConsents = []
            consentError = nil
            path.append(.createPasscode)
        } catch {
            consentError = Self.repositoryError(error)
        }
    }

    func dismissConsentError() { consentError = nil }

    // MARK: Passcode

    /// Digit entry on the create screen; moves to confirmation when four digits are in.
    func enterNewPasscode(_ value: String) {
        newPasscode = Passcode.sanitize(value)
        passcodeError = nil
        guard newPasscode.count == Passcode.length else { return }
        if let weakness = Passcode.weaknessReason(newPasscode) {
            passcodeError = weakness
            newPasscode = ""
            return
        }
        confirmation = ""
        path.append(.confirmPasscode)
    }

    func enterConfirmation(_ value: String) {
        confirmation = Passcode.sanitize(value)
        passcodeError = nil
        guard confirmation.count == Passcode.length else { return }
        guard confirmation == newPasscode else {
            // Start over from the first entry: a mismatch means one of the two was mistyped.
            passcodeError = "Нууц код таарсангүй. Дахин үүсгэнэ үү."
            confirmation = ""
            newPasscode = ""
            if path.last == .confirmPasscode { path.removeLast() }
            return
        }
        if biometricKind != nil {
            path.append(.biometrics)
        } else {
            finish(enableBiometrics: false)
        }
    }

    // MARK: Face ID (FR-019)

    /// Enabling requires a successful biometric check first, like the Profile toggle.
    func enableBiometrics() async {
        guard let kind = biometricKind else { finish(enableBiometrics: false); return }
        let succeeded = await biometrics.authenticate("\(kind.title)-ээр FinUP-д нэвтрэхийг идэвхжүүлэх")
        finish(enableBiometrics: succeeded)
    }

    func finish(enableBiometrics: Bool) {
        guard let pendingSession, newPasscode.count == Passcode.length else { return }
        UserDefaults.standard.set(enableBiometrics, forKey: ProfileStorageKey.biometricSignIn)
        session.completeSignIn(pendingSession, passcode: newPasscode)
    }

    /// From the code screen: change the number.
    func editPhone() {
        path = []
        challenge = nil
        code = ""
        codeError = nil
        codeFailure = nil
    }

    private static func repositoryError(_ error: any Error) -> RepositoryError {
        error as? RepositoryError ?? RepositoryError(message: "Холболтод алдаа гарлаа. Дахин оролдоно уу.",
                                                     reference: "SND-AUTH-0000")
    }
}
