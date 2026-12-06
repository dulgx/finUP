import Foundation

/// Situations the mock offer backend can return. Used by previews, DEBUG builds, and tests.
enum OfferMockScenario: String, CaseIterable, Identifiable, Sendable {
    /// Everything succeeds.
    case standard
    /// Offer expires in 10 minutes — urgent countdown.
    case expiringSoon
    /// Offer has already expired — acceptance is refused (AC-05).
    case expired
    /// The offer cannot be loaded.
    case loadFailure
    /// The first correct signing attempt fails on the server; a retry succeeds (FR-105).
    case signingFailure
    /// The first disbursement fails with a reference; a retry succeeds (FR-112).
    case disbursementFailure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard:            "Хэвийн"
        case .expiringSoon:        "Хугацаа дуусах дөхсөн"
        case .expired:             "Хугацаа дууссан"
        case .loadFailure:         "Ачаалах алдаа"
        case .signingFailure:      "Гарын үсгийн алдаа"
        case .disbursementFailure: "Олголтын алдаа"
        }
    }
}

/// In-memory stand-in for the lender's offer, contract, and disbursement APIs.
/// Values are illustrative; real terms always come from the loan management system.
///
/// Stateful (an actor) so it can model attempts, idempotency, and status polling.
actor MockOfferRepository: OfferRepository {
    /// The only code the mock accepts.
    static let validCode = "123456"
    static let maxCodeAttempts = 3

    let scenario: OfferMockScenario
    let latency: Duration
    let resendCooldown: TimeInterval
    let offer: LoanOffer
    let contract: LoanContract

    private var acceptance: OfferAcceptance?
    private var challenges: [String: SigningChallenge] = [:]
    private var failedAttempts = 0
    private var signingFailuresRemaining: Int
    private var signed: SignedContract?
    private var disbursementIDsByKey: [String: String] = [:]
    private var disbursements: [String: Disbursement] = [:]
    private var pollCounts: [String: Int] = [:]
    private var disbursementFailuresRemaining: Int
    private var sequence = 0

    init(scenario: OfferMockScenario = .standard,
         latency: Duration = .milliseconds(700),
         resendCooldown: TimeInterval = 60,
         now: Date = .now,
         calendar: Calendar = .current,
         stage: Stage = .offer) {
        self.scenario = scenario
        self.latency = latency
        self.resendCooldown = resendCooldown
        let expiresAt: Date? = switch scenario {
        case .expiringSoon: now.addingTimeInterval(10 * 60)
        case .expired:      now.addingTimeInterval(-3_600)
        default:            now.addingTimeInterval(47 * 3_600)
        }
        let offer = Self.sampleOffer(now: now, expiresAt: expiresAt, calendar: calendar)
        let contract = Self.sampleContract(for: offer, now: now)
        self.offer = offer
        self.contract = contract
        self.signingFailuresRemaining = scenario == .signingFailure ? 1 : 0
        self.disbursementFailuresRemaining = scenario == .disbursementFailure ? 1 : 0
        // Previews and tests can start part-way through the flow.
        if stage != .offer {
            self.acceptance = OfferAcceptance(offerID: offer.id, offerVersion: offer.version,
                                              contractID: contract.id, acceptedAt: now)
        }
        if stage == .disbursement {
            self.signed = SignedContract(contractID: contract.id, number: contract.number, signedAt: now)
        }
    }

    /// Where the mock backend's state starts.
    enum Stage: Sendable {
        case offer
        /// Offer already accepted.
        case contract
        /// Offer accepted and contract signed.
        case disbursement
    }

    // MARK: OfferRepository

    func loadOffer(applicationReference: String) async throws -> LoanOffer {
        try await Task.sleep(for: latency)
        if scenario == .loadFailure {
            throw RepositoryError(message: "Зээлийн саналыг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
                                  reference: "SND-OF-4E1B")
        }
        return offer
    }

    func acceptOffer(id: String, version: Int) async throws -> OfferAcceptance {
        try await Task.sleep(for: latency)
        // Retried acceptance of the same version is idempotent.
        if let acceptance, acceptance.offerID == id, acceptance.offerVersion == version { return acceptance }
        guard id == offer.id, version == offer.version else { throw OfferFlowError.offerChanged }
        if let expiresAt = offer.expiresAt, expiresAt <= .now { throw OfferFlowError.offerExpired }
        let result = OfferAcceptance(offerID: id, offerVersion: version, contractID: contract.id, acceptedAt: .now)
        acceptance = result
        return result
    }

    func declineOffer(id: String, version: Int) async throws {
        try await Task.sleep(for: latency)
        guard id == offer.id else { throw OfferFlowError.offerChanged }
    }

    func loadContract(id: String) async throws -> LoanContract {
        try await Task.sleep(for: latency)
        guard id == contract.id, acceptance != nil else {
            throw RepositoryError(message: "Гэрээг ачаалж чадсангүй. Саналаа дахин хүлээн авна уу.",
                                  reference: "SND-CT-0A17")
        }
        return contract
    }

    func requestSigningCode(contractID: String) async throws -> SigningChallenge {
        try await Task.sleep(for: latency)
        guard contractID == contract.id else {
            throw RepositoryError(message: "Код илгээж чадсангүй.", reference: "SND-OTP-91D2")
        }
        sequence += 1
        failedAttempts = 0
        let now = Date.now
        let challenge = SigningChallenge(
            id: "otp-\(sequence)", maskedPhone: "+976 •••• 5678", codeLength: 6,
            expiresAt: now.addingTimeInterval(5 * 60),
            resendAvailableAt: now.addingTimeInterval(resendCooldown))
        challenges[challenge.id] = challenge
        return challenge
    }

    func verifySignature(contractID: String, challengeID: String, code: String) async throws -> SignatureResult {
        try await Task.sleep(for: latency)
        if let signed, signed.contractID == contractID { return .signed(signed) }
        guard let challenge = challenges[challengeID], contractID == contract.id else { return .codeExpired }
        guard challenge.expiresAt > .now else { return .codeExpired }
        guard failedAttempts < Self.maxCodeAttempts else { return .locked }
        guard code == Self.validCode else {
            failedAttempts += 1
            let remaining = Self.maxCodeAttempts - failedAttempts
            return remaining > 0 ? .invalidCode(attemptsRemaining: remaining) : .locked
        }
        if signingFailuresRemaining > 0 {
            signingFailuresRemaining -= 1
            challenges[challengeID] = nil
            throw RepositoryError(message: "Гарын үсгийг баталгаажуулж чадсангүй. Гэрээнд гарын үсэг зураагүй тул зээл олгогдохгүй. Дахин оролдоно уу.",
                                  reference: "SND-SG-5C80")
        }
        let result = SignedContract(contractID: contractID, number: contract.number, signedAt: .now)
        signed = result
        return .signed(result)
    }

    func loadDisbursementAccounts() async throws -> [BankAccount] {
        try await Task.sleep(for: latency)
        return Self.accounts
    }

    func startDisbursement(contractID: String, accountID: String, idempotencyKey: String) async throws -> Disbursement {
        try await Task.sleep(for: latency)
        // Duplicate protection (FR-113): same key → same disbursement, never a second transfer.
        if let existingID = disbursementIDsByKey[idempotencyKey], let existing = disbursements[existingID] {
            return existing
        }
        guard signed?.contractID == contractID else {
            // AC-06: no disbursement without a verified signature.
            throw RepositoryError(message: "Гэрээнд гарын үсэг зураагүй байна.", reference: "SND-DB-1F00")
        }
        guard let account = Self.accounts.first(where: { $0.id == accountID }), account.isVerified else {
            throw RepositoryError(message: "Сонгосон данс баталгаажаагүй байна.", reference: "SND-DB-2A31")
        }
        sequence += 1
        let now = Date.now
        let disbursement = Disbursement(
            id: "disb-\(sequence)", reference: "OLG-2026-\(String(format: "%06d", 4_812 + sequence))",
            amount: offer.cost.netDisbursed, account: account, status: .pending,
            requestedAt: now, updatedAt: now, completedAt: nil, failureReason: nil, retryAllowed: false)
        disbursementIDsByKey[idempotencyKey] = disbursement.id
        disbursements[disbursement.id] = disbursement
        pollCounts[disbursement.id] = 0
        return disbursement
    }

    /// Each call advances the mock one step: pending → processing → disbursed (or failed).
    func disbursementStatus(id: String) async throws -> Disbursement {
        try await Task.sleep(for: latency)
        guard let current = disbursements[id] else {
            throw RepositoryError(message: "Олголтын мэдээлэл олдсонгүй.", reference: "SND-DB-404")
        }
        guard current.status == .pending || current.status == .processing else { return current }
        let count = (pollCounts[id] ?? 0) + 1
        pollCounts[id] = count
        let now = Date.now
        let next: Disbursement
        if count == 1 {
            next = current.with(status: .processing, updatedAt: now)
        } else if disbursementFailuresRemaining > 0 {
            disbursementFailuresRemaining -= 1
            next = Disbursement(
                id: current.id, reference: current.reference, amount: current.amount, account: current.account,
                status: .failed, requestedAt: current.requestedAt, updatedAt: now, completedAt: nil,
                failureReason: "Хүлээн авах банкны систем хариу өгсөнгүй.", retryAllowed: true)
        } else {
            next = Disbursement(
                id: current.id, reference: current.reference, amount: current.amount, account: current.account,
                status: .disbursed, requestedAt: current.requestedAt, updatedAt: now, completedAt: now,
                failureReason: nil, retryAllowed: false)
        }
        disbursements[id] = next
        return next
    }

    // MARK: Sample data

    static let accounts: [BankAccount] = [
        BankAccount(id: "acc-khan", bankName: "Хаан банк", holderName: "Бат-Эрдэнэ Б.",
                    lastDigits: "4821", isVerified: true),
        BankAccount(id: "acc-golomt", bankName: "Голомт банк", holderName: "Бат-Эрдэнэ Б.",
                    lastDigits: "0937", isVerified: true),
        BankAccount(id: "acc-tdb", bankName: "Худалдаа хөгжлийн банк", holderName: "Бат-Эрдэнэ Б.",
                    lastDigits: "7710", isVerified: false),
    ]

    /// 5,000,000 ₮ · 12 months · 2.4% per month · annuity · 1% fee deducted at disbursement.
    static func sampleOffer(now: Date = .now, expiresAt: Date?, calendar: Calendar = .current) -> LoanOffer {
        let principal: Decimal = 5_000_000
        let rate: Decimal = 2.4
        let months = 12
        let firstDue = calendar.date(byAdding: .month, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let schedule = OfferMath.annuitySchedule(principal: principal, monthlyRatePercent: rate, months: months,
                                                 firstDueDate: firstDue, calendar: calendar)
        let fee = OfferFee(id: "fee-origination", name: "Зээл олголтын шимтгэл (1%)",
                           amount: OfferMath.roundToTugrik(principal / 100), timing: .deductedAtDisbursement)
        let apr = OfferMath.effectiveAnnualRatePercent(netAdvance: principal - fee.amount,
                                                       installments: schedule.map(\.amount))
        return LoanOffer(
            id: "offer-7731", version: 2, applicationReference: "SND-2026-004812",
            productName: "Хэрэглээний зээл", principal: principal, termMonths: months,
            monthlyRatePercent: rate, effectiveAnnualRatePercent: apr, repaymentMethod: .annuity,
            fees: [fee], schedule: schedule, issuedAt: now.addingTimeInterval(-3_600), expiresAt: expiresAt,
            // TODO(Legal): replace with approved wording and actual penalty / prepayment rules.
            materialTerms: [
                MaterialTerm(id: "late", title: "Хугацаа хэтрүүлбэл",
                             body: "Төлөлт хоцорсон өдөр бүр хугацаа хэтэрсэн үндсэн зээлд гэрээний хүүгийн 20%-иас ихгүй нэмэгдүүлсэн хүү тооцно. Зээлийн мэдээллийн санд бүртгэгдэж болно.",
                             systemImage: "exclamationmark.triangle"),
                MaterialTerm(id: "early", title: "Хугацаанаас өмнө төлөх",
                             body: "Зээлээ хүссэн үедээ бүрэн эсвэл хэсэгчлэн төлж болно. Нэмэлт шимтгэл байхгүй; хүүг бодит ашигласан хоногоор тооцно.",
                             systemImage: "checkmark.circle"),
                MaterialTerm(id: "extension", title: "Хугацаа сунгах",
                             body: "Төлөхөд хүндрэлтэй бол төлөх өдрөөс өмнө хүсэлт гаргана. Сунгалт банкны шийдвэрээр хийгдэнэ.",
                             systemImage: "calendar.badge.clock"),
                MaterialTerm(id: "insurance", title: "Барьцаа ба даатгал",
                             body: "Энэ зээлд барьцаа хөрөнгө, заавал даатгал шаардахгүй.",
                             systemImage: "shield"),
            ])
    }

    /// Mock contract text. TODO(Legal): replace with the approved template from the backend (FR-100).
    static func sampleContract(for offer: LoanOffer, now: Date = .now) -> LoanContract {
        let cost = offer.cost
        let amount = MoneyFormat.amount(offer.principal)
        return LoanContract(
            id: "contract-7731", number: "ЗГ-2026/0812", offerID: offer.id, offerVersion: offer.version,
            title: "Зээлийн гэрээ",
            sections: [
                ContractSection(id: "s0", heading: "Анхааруулга",
                                body: "Энэ бол туршилтын загвар текст бөгөөд хуулийн хяналт хийгдээгүй. Бодит гэрээний текстийг зээлдүүлэгч баталсан загвараас үүсгэнэ."),
                ContractSection(id: "s1", heading: "1. Ерөнхий зүйл",
                                body: "Энэхүү гэрээгээр Зээлдүүлэгч нь Зээлдэгчид \(amount) зээл олгох, Зээлдэгч нь зээлийг хүүгийн хамт гэрээнд заасан хугацаанд эргүүлэн төлөх харилцааг зохицуулна. Гэрээ нь \(offer.applicationReference) дугаартай хүсэлт болон саналын \(offer.version)-р хувилбарт үндэслэнэ."),
                ContractSection(id: "s2", heading: "2. Зээлийн дүн ба хугацаа",
                                body: "Зээлийн дүн \(amount), хугацаа \(offer.termMonths) сар. Зээл олголтын шимтгэлийг хассан \(MoneyFormat.amount(cost.netDisbursed)) Зээлдэгчийн баталгаажсан дансанд шилжинэ."),
                ContractSection(id: "s3", heading: "3. Хүү ба шимтгэл",
                                body: "Зээлийн хүү сарын \(OfferMath.percentText(offer.monthlyRatePercent)), бодит өртөг жилийн \(OfferMath.percentText(offer.effectiveAnnualRatePercent)). Нийт хүү \(MoneyFormat.amount(cost.totalInterest)), нийт шимтгэл \(MoneyFormat.amount(cost.totalFees)). Энэ гэрээнд заагаагүй шимтгэл, хураамж авахгүй."),
                ContractSection(id: "s4", heading: "4. Төлөлтийн хуваарь",
                                body: "Зээлдэгч нь зээлийг \(offer.termMonths) удаагийн \(offer.repaymentMethod.label.lowercased()) төлөлтөөр, нийт \(MoneyFormat.amount(cost.totalRepayable)) төлнө. Төлөлтийн огноо, дүнг энэхүү гэрээний салшгүй хэсэг болох төлөлтийн хуваарьт заана. Төлөх өдөр амралтын өдөр таарвал дараагийн ажлын өдөр төлнө."),
                ContractSection(id: "s5", heading: "5. Хугацаа хэтрүүлсний үр дагавар",
                                body: "Төлөлтийг хугацаанд нь төлөөгүй тохиолдолд хугацаа хэтэрсэн үндсэн зээлд гэрээний хүүгийн 20%-иас ихгүй нэмэгдүүлсэн хүү тооцно. 90 хоногоос дээш хугацаа хэтэрсэн тохиолдолд зээлийн мэдээллийн санд муу зээлээр бүртгэгдэж, Зээлдүүлэгч гэрээг цуцлах эрхтэй."),
                ContractSection(id: "s6", heading: "6. Хугацаанаас өмнө төлөх",
                                body: "Зээлдэгч зээлийг хугацаанаас өмнө бүрэн эсвэл хэсэгчлэн төлөх эрхтэй. Энэ тохиолдолд хүүг бодит ашигласан хоногоор тооцох ба нэмэлт шимтгэл авахгүй."),
                ContractSection(id: "s7", heading: "7. Талуудын эрх, үүрэг",
                                body: "Зээлдүүлэгч нь зээлийн үлдэгдэл, төлөлтийн мэдээллийг аппликейшнээр тогтмол мэдээлнэ. Зээлдэгч нь холбоо барих мэдээлэл, орлогын эх үүсвэр өөрчлөгдсөн тохиолдолд 14 хоногийн дотор мэдэгдэнэ."),
                ContractSection(id: "s8", heading: "8. Мэдээллийн нууцлал",
                                body: "Зээлдэгчийн хувийн мэдээллийг Хүний хувийн мэдээлэл хамгаалах тухай хуулийн дагуу зөвхөн энэ гэрээний зорилгоор боловсруулна. Зээлийн мэдээллийн санд мэдээлэл өгөх нь хуулиар тогтоосон үүрэг юм."),
                ContractSection(id: "s9", heading: "9. Маргаан шийдвэрлэх",
                                body: "Гэрээтэй холбоотой маргааныг талууд харилцан тохиролцох замаар шийдвэрлэнэ. Тохиролцоонд хүрээгүй бол Монгол Улсын хууль тогтоомжийн дагуу шүүхээр шийдвэрлүүлнэ. Зээлдэгч гомдлоо аппликейшний Тусламж хэсгээр гаргаж болно."),
                ContractSection(id: "s10", heading: "10. Бусад",
                                body: "Гэрээ нь Зээлдэгч цахим гарын үсэг зурж, Зээлдүүлэгч баталгаажуулсан мөчөөс хүчин төгөлдөр болно. Цахим гарын үсэг нь гараар зурсан гарын үсэгтэй адил хүчинтэй. Гарын үсэг зурсан гэрээг аппликейшний Зээл хэсгээс хүссэн үедээ үзэж болно."),
            ],
            consents: [
                ContractConsent(id: "read", text: "Гэрээний нөхцөлийг бүрэн уншиж, ойлгосон.", isRequired: true),
                ContractConsent(id: "schedule", text: "Төлөлтийн хуваарь, нийт төлөх дүн болон хугацаа хэтрүүлсний үр дагаврыг хүлээн зөвшөөрч байна.", isRequired: true),
                ContractConsent(id: "esign", text: "Цахим гарын үсэг гараар зурсан гарын үсэгтэй адил хүчинтэй болохыг зөвшөөрч байна.", isRequired: true),
                ContractConsent(id: "marketing", text: "Шинэ бүтээгдэхүүн, урамшууллын талаарх мэдээлэл авахыг зөвшөөрч байна.", isRequired: false),
            ],
            generatedAt: now)
    }
}

private extension Disbursement {
    func with(status: DisbursementStatus, updatedAt: Date) -> Disbursement {
        Disbursement(id: id, reference: reference, amount: amount, account: account, status: status,
                     requestedAt: requestedAt, updatedAt: updatedAt, completedAt: completedAt,
                     failureReason: failureReason, retryAllowed: retryAllowed)
    }
}
