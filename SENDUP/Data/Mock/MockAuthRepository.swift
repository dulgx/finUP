import Foundation

/// In-memory stand-in for the lender's authentication service.
///
/// - `99112233` is an existing customer (sign-in); any other supported number registers.
/// - `88000000` hits the resend limit.
/// - The only valid code is `validCode`; three wrong codes lock the number.
actor MockAuthRepository: AuthRepository {
    static let validCode = "123456"
    static let existingPhone = "99112233"
    static let rateLimitedPhone = "88000000"
    static let maxCodeAttempts = 3

    static let consents = [
        RequiredConsent(id: "terms", title: "Үйлчилгээний нөхцөл", version: "2026.1",
                        summary: "FinUP-ын зээлийн үйлчилгээг ашиглах нөхцөл, талуудын эрх үүрэг."),
        RequiredConsent(id: "privacy", title: "Хувийн мэдээллийн бодлого", version: "2026.1",
                        summary: "Таны мэдээллийг ямар зорилгоор, хэр хугацаанд боловсруулах тухай."),
    ]

    private let latency: Duration
    private let resendCooldown: TimeInterval
    private let sessionLifetime: TimeInterval
    private var sequence = 0
    private var challenges: [String: (challenge: OTPChallenge, phone: String)] = [:]
    private var failedAttempts: [String: Int] = [:]
    private(set) var acceptedConsentIDs: [String] = []
    private(set) var revokedTokens: Set<String> = []

    init(latency: Duration = .milliseconds(700), resendCooldown: TimeInterval = 45,
         sessionLifetime: TimeInterval = 30 * 24 * 3600) {
        self.latency = latency
        self.resendCooldown = resendCooldown
        self.sessionLifetime = sessionLifetime
    }

    func requestCode(phone: String) async throws -> OTPChallenge {
        try await Task.sleep(for: latency)
        guard PhoneNumber.isSupportedMobile(phone) else { throw AuthFlowError.unsupportedNumber }
        if phone == Self.rateLimitedPhone {
            throw AuthFlowError.rateLimited(retryAt: .now.addingTimeInterval(15 * 60))
        }
        sequence += 1
        failedAttempts[phone] = 0
        let now = Date.now
        let challenge = OTPChallenge(
            id: "auth-otp-\(sequence)",
            purpose: phone == Self.existingPhone ? .signIn : .registration,
            maskedPhone: PhoneMasking.masked(phone), codeLength: 6,
            expiresAt: now.addingTimeInterval(5 * 60),
            resendAvailableAt: now.addingTimeInterval(resendCooldown))
        challenges[challenge.id] = (challenge, phone)
        return challenge
    }

    func verifyCode(challengeID: String, code: String) async throws -> OTPVerificationResult {
        try await Task.sleep(for: latency)
        guard let (challenge, phone) = challenges[challengeID], challenge.expiresAt > .now else { return .codeExpired }
        let failed = failedAttempts[phone, default: 0]
        guard failed < Self.maxCodeAttempts else { return .locked }
        guard code == Self.validCode else {
            failedAttempts[phone] = failed + 1
            let remaining = Self.maxCodeAttempts - failed - 1
            return remaining > 0 ? .invalidCode(attemptsRemaining: remaining) : .locked
        }
        challenges[challengeID] = nil
        let isExisting = challenge.purpose == .signIn
        return .verified(makeSession(phone: phone,
                                     firstName: isExisting ? "Бат" : nil,
                                     pendingConsents: isExisting ? [] : Self.consents))
    }

    func acceptConsents(_ consents: [RequiredConsent], session: AuthSession) async throws {
        try await Task.sleep(for: latency)
        acceptedConsentIDs.append(contentsOf: consents.map(\.id))
    }

    func refresh(_ session: AuthSession) async throws -> AuthSession {
        try await Task.sleep(for: latency)
        guard !revokedTokens.contains(session.refreshToken) else { throw AuthFlowError.sessionExpired }
        revokedTokens.insert(session.refreshToken)   // refresh tokens are single-use
        sequence += 1
        return AuthSession(accessToken: "mock-access-\(sequence)", refreshToken: "mock-refresh-\(sequence)",
                           expiresAt: .now.addingTimeInterval(sessionLifetime),
                           customerFirstName: session.customerFirstName,
                           maskedPhone: session.maskedPhone, pendingConsents: session.pendingConsents)
    }

    func signOut(_ session: AuthSession) async throws {
        try await Task.sleep(for: latency)
        revokedTokens.insert(session.refreshToken)
    }

    private func makeSession(phone: String?, firstName: String?, pendingConsents: [RequiredConsent]) -> AuthSession {
        sequence += 1
        return AuthSession(accessToken: "mock-access-\(sequence)", refreshToken: "mock-refresh-\(sequence)",
                           expiresAt: .now.addingTimeInterval(sessionLifetime),
                           customerFirstName: firstName,
                           maskedPhone: phone.map(PhoneMasking.masked) ?? "",
                           pendingConsents: pendingConsents)
    }
}
