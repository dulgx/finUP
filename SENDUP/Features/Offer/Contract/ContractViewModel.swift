import Foundation
import Observation

/// Contract review + OTP e-signature (FR-100 … FR-106, AC-06).
@MainActor
@Observable
final class ContractViewModel {
    enum Phase: Equatable {
        case loading
        case loaded(LoanContract)
        case failed(RepositoryError)
    }

    /// The signing sheet's state machine.
    enum SigningStep: Equatable {
        /// Sheet closed.
        case idle
        case requestingCode
        case entering
        case verifying
        /// Backend-verified. Only this step lets the flow continue to disbursement (AC-06).
        case signed(SignedContract)
        case failed(SigningFailure)
    }

    enum SigningFailure: Equatable {
        /// Code could not be sent. Retry requests a new code.
        case codeRequest(RepositoryError)
        /// Signature verification failed on the server (FR-105). Nothing was signed.
        case server(RepositoryError)
        /// Too many wrong codes — no retry from the app.
        case locked

        var allowsRetry: Bool { self != .locked }
    }

    private(set) var phase: Phase = .loading
    private(set) var gate = ContractSigningGate(required: [])
    private(set) var step: SigningStep = .idle
    private(set) var challenge: SigningChallenge?
    /// Inline message under the code field (wrong / expired code).
    private(set) var codeError: String?
    private(set) var isRetrying = false
    /// Digits entered so far, always sanitized.
    private(set) var code = ""

    private let repository: any OfferRepository
    let contractID: String

    init(repository: any OfferRepository, contractID: String) {
        self.repository = repository
        self.contractID = contractID
    }

    var contract: LoanContract? {
        if case .loaded(let contract) = phase { contract } else { nil }
    }

    var codeLength: Int { challenge?.codeLength ?? OTPCode.defaultLength }
    var resendTimer: ResendTimer? { challenge.map { ResendTimer(availableAt: $0.resendAvailableAt) } }
    var isSheetPresented: Bool { step != .idle }
    var signedContract: SignedContract? {
        if case .signed(let signed) = step { signed } else { nil }
    }

    // MARK: Contract

    func load() async {
        if case .loaded = phase { return }
        phase = .loading
        await fetch()
    }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    func markReachedEnd() { gate.reachedEnd = true }
    func confirmRead() { gate.confirmedRead = true }
    func toggleConsent(_ id: String) { gate.toggle(id) }

    // MARK: Signing

    /// Opens the sheet and sends the first code.
    func beginSigning() async {
        guard gate.canSign, step == .idle || isFailedRetryable else { return }
        await requestCode()
    }

    func requestCode(now: Date = .now) async {
        if let timer = resendTimer, step == .entering, !timer.canResend(at: now) { return }
        step = .requestingCode
        code = ""
        codeError = nil
        do {
            challenge = try await repository.requestSigningCode(contractID: contractID)
            step = .entering
        } catch {
            step = .failed(.codeRequest(Self.repositoryError(error)))
        }
    }

    /// Accepts typed or pasted input; keeps digits only, up to the code length.
    func updateCode(_ raw: String) {
        guard step == .entering else { return }
        code = OTPCode.sanitize(raw, length: codeLength)
        if !code.isEmpty { codeError = nil }
    }

    /// Verifies the entered code. Called automatically when the last digit arrives.
    func submitCode() async {
        guard step == .entering, let challenge, OTPCode.isComplete(code, length: challenge.codeLength) else { return }
        step = .verifying
        codeError = nil
        do {
            switch try await repository.verifySignature(contractID: contractID, challengeID: challenge.id, code: code) {
            case .signed(let signed):
                step = .signed(signed)
            case .invalidCode(let remaining):
                code = ""
                codeError = OTPCode.invalidMessage(attemptsRemaining: remaining)
                step = .entering
            case .codeExpired:
                code = ""
                codeError = "Кодын хугацаа дууссан. Шинэ код авна уу."
                // Allow an immediate resend.
                self.challenge = SigningChallenge(id: challenge.id, maskedPhone: challenge.maskedPhone,
                                                  codeLength: challenge.codeLength, expiresAt: challenge.expiresAt,
                                                  resendAvailableAt: .distantPast)
                step = .entering
            case .locked:
                step = .failed(.locked)
            }
        } catch {
            code = ""
            step = .failed(.server(Self.repositoryError(error)))
        }
    }

    /// Closes the sheet. Not allowed while the backend is verifying.
    func cancelSigning() {
        guard step != .verifying else { return }
        if case .signed = step { return }
        step = .idle
        code = ""
        codeError = nil
    }

    private var isFailedRetryable: Bool {
        if case .failed(let failure) = step { failure.allowsRetry } else { false }
    }

    private func fetch() async {
        do {
            let contract = try await repository.loadContract(id: contractID)
            phase = .loaded(contract)
            gate = ContractSigningGate(reachedEnd: gate.reachedEnd, confirmedRead: gate.confirmedRead,
                                       accepted: gate.accepted, required: contract.requiredConsentIDs)
        } catch is CancellationError {
        } catch {
            phase = .failed(Self.repositoryError(error))
        }
    }

    private static func repositoryError(_ error: any Error) -> RepositoryError {
        (error as? RepositoryError)
            ?? RepositoryError(message: "Тодорхойгүй алдаа гарлаа. Дахин оролдоно уу.", reference: "SND-UNKNOWN")
    }
}
