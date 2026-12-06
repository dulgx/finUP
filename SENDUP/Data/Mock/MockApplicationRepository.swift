import Foundation

/// Situations the mock application backend can simulate (DEBUG, previews, tests).
enum ApplicationMockScenario: String, CaseIterable, Identifiable, Sendable {
    /// Every call succeeds.
    case success
    /// Identity verification returns `failed` with retry guidance (FR-027).
    case identityFailed
    /// The first submission fails with a server error; a retry with the same key succeeds (FR-194).
    case submitFailsOnce
    /// Submission fails because the device is offline (FR-193).
    case offline
    /// The setup (products, profile, consents) cannot be loaded.
    case setupFailure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .success:         "Амжилттай"
        case .identityFailed:  "Иргэний үнэмлэх баталгаажаагүй"
        case .submitFailsOnce: "Илгээх үед алдаа (1 удаа)"
        case .offline:         "Интернэтгүй"
        case .setupFailure:    "Ачаалж чадсангүй"
        }
    }
}

/// In-memory stand-in for the lender's application API.
///
/// An actor because it keeps state: submissions are de-duplicated by idempotency key, exactly as
/// the real backend must do (FR-064). Values are illustrative only.
actor MockApplicationRepository: ApplicationRepository {
    let scenario: ApplicationMockScenario
    let latency: Duration
    private let fixedNow: Date?

    private var receiptsByKey: [UUID: ApplicationReceipt] = [:]
    private var details: [String: ApplicationDetail] = [:]
    private var submitAttempts = 0
    private var nextSequence = 4_813

    init(scenario: ApplicationMockScenario = .success,
         latency: Duration = .milliseconds(700),
         now: Date? = nil) {
        self.scenario = scenario
        self.latency = latency
        self.fixedNow = now
    }

    /// Number of distinct applications created — tests use it to prove duplicate protection.
    var createdApplicationCount: Int { receiptsByKey.count }

    private var now: Date { fixedNow ?? .now }

    // MARK: ApplicationRepository

    func loadSetup() async throws -> ApplicationSetup {
        try await Task.sleep(for: latency)
        if scenario == .setupFailure {
            throw RepositoryError(message: "Зээлийн мэдээллийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
                                  reference: "SND-APP-5C10")
        }
        return ApplicationSetup(products: MockDashboardRepository.products,
                                profile: Self.profile,
                                consents: Self.consents)
    }

    func uploadDocument(_ side: DocumentSide) async throws -> String {
        try await Task.sleep(for: latency / 2)
        return "doc-\(side.rawValue)-\(UUID().uuidString.prefix(8).lowercased())"
    }

    func verifyIdentity(registerNumber: String, documentIDs: [DocumentSide: String]) async throws
        -> IdentityVerificationResult {
        try await Task.sleep(for: latency)
        let reference = "KYC-\(registerNumber.suffix(4))-\(UUID().uuidString.prefix(4).uppercased())"
        guard scenario != .identityFailed else {
            return IdentityVerificationResult(
                reference: reference,
                status: .failed(reason: "Зургийн мэдээлэл тод харагдахгүй байна. Гэрэлтэй газар, "
                                + "үнэмлэхээ бүтнээр нь багтааж дахин авна уу."))
        }
        return IdentityVerificationResult(reference: reference, status: .verified)
    }

    func submit(_ submission: ApplicationSubmission) async throws -> ApplicationReceipt {
        try await Task.sleep(for: latency)
        submitAttempts += 1

        // Replay of a known key returns the original application, never a second one.
        if let existing = receiptsByKey[submission.idempotencyKey] { return existing }

        switch scenario {
        case .offline:
            throw URLError(.notConnectedToInternet)
        case .submitFailsOnce where submitAttempts == 1:
            throw RepositoryError(message: "Хүсэлтийг илгээж чадсангүй. Таны мэдээлэл хадгалагдсан тул дахин оролдоно уу.",
                                  reference: "SND-APP-9B42")
        default:
            break
        }

        let id = "app-\(nextSequence)"
        let reference = String(format: "SND-2026-%06d", nextSequence)
        nextSequence += 1

        let submittedAt = now
        let product = MockDashboardRepository.products.first { $0.id == submission.productID }
        let summary = ApplicationSummary(
            id: id, reference: reference,
            productName: product?.name ?? "Зээл",
            requestedAmount: submission.amount, termMonths: submission.termMonths,
            status: .submitted, updatedAt: submittedAt,
            nextStep: "Бид таны хүсэлтийг шалгаж эхэлнэ. Ихэвчлэн 1 ажлын өдөр шаардагдана.")
        let receipt = ApplicationReceipt(summary: summary, submittedAt: submittedAt)
        receiptsByKey[submission.idempotencyKey] = receipt

        // The tracking view then shows the application moving into review.
        let reviewStarted = submittedAt.addingTimeInterval(60)
        let reviewing = ApplicationSummary(
            id: id, reference: reference, productName: summary.productName,
            requestedAmount: summary.requestedAmount, termMonths: summary.termMonths,
            status: .underReview, updatedAt: reviewStarted,
            nextStep: "Бид таны хүсэлтийг шалгаж байна. Шийдвэр гармагц мэдэгдэл илгээнэ.")
        details[id] = ApplicationDetail(
            summary: reviewing, submittedAt: submittedAt,
            milestones: [
                .init(stage: .submitted, state: .done, date: submittedAt),
                .init(stage: .review, state: .current, date: reviewStarted),
                .init(stage: .decision, state: .upcoming, date: nil),
                .init(stage: .contract, state: .upcoming, date: nil),
                .init(stage: .disbursement, state: .upcoming, date: nil),
            ],
            asOf: reviewStarted)
        return receipt
    }

    func loadApplication(id: String) async throws -> ApplicationDetail {
        try await Task.sleep(for: latency)
        if let detail = details[id] { return detail }
        throw RepositoryError(message: "Хүсэлтийн мэдээлэл олдсонгүй.", reference: "SND-APP-404")
    }

    // MARK: Fixtures

    static let profile = ApplicantPrefill(lastName: "Дорж", firstName: "Бат", registerNumber: "", phone: "99112233")

    static let consents: [ConsentDocument] = [
        ConsentDocument(
            kind: .dataProcessing, version: "2026.1",
            title: "Хувийн мэдээлэл боловсруулах",
            summary: "Зээлийн хүсэлтийг шийдвэрлэхэд таны овог нэр, регистр, холбоо барих болон орлогын мэдээллийг ашиглана.",
            body: "SENDUP нь таны оруулсан хувийн мэдээллийг зөвхөн зээлийн хүсэлтийг хүлээн авах, "
                + "шалгах, шийдвэрлэх зорилгоор боловсруулна. Мэдээллийг хуульд заасан хугацаанд хадгалж, "
                + "гуравдагч этгээдэд зөвхөн хуулийн дагуу шилжүүлнэ. Та зөвшөөрлөө хүссэн үедээ цуцлах "
                + "хүсэлт гаргаж болох бөгөөд энэ тохиолдолд шинэ зээлийн хүсэлт хүлээн авах боломжгүй болно."),
        ConsentDocument(
            kind: .creditBureau, version: "2026.1",
            title: "Зээлийн мэдээллийн санд лавлагаа авах",
            summary: "Зээлийн мэдээллийн сангаас таны зээлийн түүхийн лавлагааг авна.",
            body: "Зээлийн эрсдэлийг үнэлэхийн тулд SENDUP нь Монголбанкны Зээлийн мэдээллийн сангаас "
                + "таны зээлийн түүх, одоогийн өр төлбөрийн мэдээллийг лавлана. Лавлагаа нь зөвхөн энэ "
                + "хүсэлтэд хамаарна."),
        ConsentDocument(
            kind: .marketing, version: "2026.1",
            title: "Санал, урамшууллын мэдээлэл авах",
            summary: "Шинэ бүтээгдэхүүн, урамшууллын талаар мэдэгдэл авна. Сонголттой.",
            body: "Та энэ зөвшөөрлийг өгөхгүй байсан ч зээлийн хүсэлт, үйлчилгээний мэдэгдэлд нөлөөлөхгүй. "
                + "Тохиргоо хэсгээс хүссэн үедээ өөрчилж болно."),
    ]
}
