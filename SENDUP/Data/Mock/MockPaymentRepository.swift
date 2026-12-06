import Foundation

/// How the mock backend resolves a payment after the customer acts in their bank app or transfers.
enum MockPaymentOutcome: String, CaseIterable, Identifiable, Sendable {
    case succeeds
    case fails
    case expires
    /// Never leaves `processing` — exercises the "still checking" state.
    case staysProcessing
    /// The first submit creates the intent but its response is lost (timeout). A resubmit with the
    /// same idempotency key must return the same intent without a second charge (AC-10).
    case timeoutOnSubmit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .succeeds:        "Амжилттай"
        case .fails:           "Амжилтгүй"
        case .expires:         "Хугацаа дууссан"
        case .staysProcessing: "Удаан боловсруулалт"
        case .timeoutOnSubmit: "Илгээх үед хугацаа хэтэрсэн"
        }
    }
}

/// In-memory stand-in for the payments API. Enforces the idempotency contract of `PaymentRepository`
/// and counts charges so tests can prove a retry never double-charges.
actor MockPaymentRepository: PaymentRepository {
    let outcome: MockPaymentOutcome
    let latency: Duration
    let failsToLoadOptions: Bool

    /// Number of intents created — i.e. charges the provider would attempt. Tests assert on this.
    private(set) var chargeCount = 0
    private(set) var submitCallCount = 0

    private struct Record {
        var intent: PaymentIntent
        var steps: [PaymentStatus]
        var nextStep = 0
    }

    private var recordsById: [String: Record] = [:]
    private var intentIdByKey: [String: String] = [:]
    private var sequence = 0

    init(outcome: MockPaymentOutcome = .succeeds,
         latency: Duration = .milliseconds(700),
         failsToLoadOptions: Bool = false) {
        self.outcome = outcome
        self.latency = latency
        self.failsToLoadOptions = failsToLoadOptions
    }

    // MARK: - PaymentRepository

    func repaymentOptions(for loan: Loan) async throws -> RepaymentOptions {
        try await Task.sleep(for: latency)
        if failsToLoadOptions {
            throw RepositoryError(message: "Төлбөрийн мэдээллийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
                                  reference: "SND-PAY-4E21")
        }
        let isOpen = loan.status != .closed && loan.outstanding > 0
        let minimum: Decimal = 10_000
        return RepaymentOptions(
            loanId: loan.id,
            nextInstallment: loan.schedule.first { $0.status == .due || $0.status == .upcoming },
            overdueAmount: loan.overdue?.amount,
            customRange: isOpen && loan.outstanding >= minimum ? minimum...loan.outstanding : nil,
            allowsEarlySettlement: isOpen,
            merchantName: "SENDUP ББСБ",
            allocationNote: "Төлөлт эхлээд хугацаа хэтэрсэн дүн, дараа нь хүү, үлдсэн нь үндсэн зээлд төвлөрнө.",
            methods: Self.methods,
            asOf: .now)
    }

    func settlementQuote(for loan: Loan) async throws -> SettlementQuote {
        try await Task.sleep(for: latency)
        // Illustrative only — the real figure comes from the loan management system.
        let interest = Self.round(loan.outstanding * loan.monthlyRatePercent / 100 / 2)
        let fees: Decimal = 0
        return SettlementQuote(
            id: "quote-\(loan.id)-\(Int(Date.now.timeIntervalSince1970))", loanId: loan.id,
            amount: loan.outstanding + interest + fees, principal: loan.outstanding,
            interest: interest, fees: fees,
            validUntil: .now.addingTimeInterval(15 * 60), asOf: .now)
    }

    func submitPayment(_ request: PaymentRequest) async throws -> PaymentIntent {
        submitCallCount += 1
        try await Task.sleep(for: latency)

        // Idempotency: the same key always returns the same intent, never a new charge.
        if let existingId = intentIdByKey[request.idempotencyKey], let record = recordsById[existingId] {
            return record.intent
        }

        guard let method = Self.methods.first(where: { $0.id == request.methodId }), method.isAvailable else {
            throw RepositoryError(message: "Сонгосон төлбөрийн хэрэгсэл одоогоор боломжгүй байна.",
                                  reference: "SND-PAY-M01")
        }

        sequence += 1
        chargeCount += 1
        let reference = String(format: "PAY-2026-%06d", 4_810 + sequence)
        let now = Date.now
        let intent = PaymentIntent(
            id: "pi-\(sequence)", reference: reference, idempotencyKey: request.idempotencyKey,
            loanId: request.loanId, loanContractNumber: "ЗГ-2026/0731", purpose: request.purpose,
            amount: request.amount, fee: method.fee, methodKind: method.kind, methodTitle: method.title,
            status: .pending, nextAction: Self.nextAction(for: method.kind, reference: reference),
            statusMessage: nil, createdAt: now, updatedAt: now)
        recordsById[intent.id] = Record(intent: intent, steps: steps)
        intentIdByKey[request.idempotencyKey] = intent.id

        if outcome == .timeoutOnSubmit && chargeCount == 1 {
            // The intent exists server-side, but the client never hears back.
            throw RepositoryError(message: "Холболт тасарлаа. Таны төлбөрийн төлөвийг шалгаж байна.",
                                  reference: "SND-PAY-T408")
        }
        return intent
    }

    func paymentStatus(intentId: String) async throws -> PaymentIntent {
        try await Task.sleep(for: latency)
        guard var record = recordsById[intentId] else {
            throw RepositoryError(message: "Төлбөр олдсонгүй.", reference: "SND-PAY-404")
        }
        if record.nextStep < record.steps.count {
            let status = record.steps[record.nextStep]
            record.nextStep += 1
            record.intent = record.intent.with(status: status, statusMessage: Self.message(for: status),
                                               updatedAt: .now)
            recordsById[intentId] = record
        }
        return record.intent
    }

    // MARK: - Fixtures

    static let methods: [PaymentMethod] = [
        PaymentMethod(id: "qpay", kind: .bankApp, title: "Банкны апп (QPay)",
                      subtitle: "Өөрийн банкны аппаар шууд төлөх", fee: 0, isAvailable: true),
        PaymentMethod(id: "transfer", kind: .bankTransfer, title: "Дансаар шилжүүлэх",
                      subtitle: "Гүйлгээний утга дээр лавлах дугаараа бичнэ", fee: 0, isAvailable: true),
        PaymentMethod(id: "card", kind: .savedCard, title: "Хадгалсан карт",
                      subtitle: "Удахгүй", fee: 0, isAvailable: false),
    ]

    private var steps: [PaymentStatus] {
        switch outcome {
        case .succeeds, .timeoutOnSubmit: [.processing, .succeeded]
        case .fails:                      [.processing, .failed]
        case .expires:                    [.expired]
        case .staysProcessing:            [.processing]
        }
    }

    private static func nextAction(for kind: PaymentMethodKind, reference: String) -> PaymentNextAction? {
        switch kind {
        case .bankApp:
            let banks = [("Хаан банк", "khanbank"), ("Голомт банк", "golomtbank"),
                         ("Худалдаа хөгжлийн банк", "tdbbank"), ("Төрийн банк", "statebank")]
            return .openBankApp(banks.compactMap { name, scheme in
                URL(string: "\(scheme)://q?qPay_QRcode=\(reference)").map { BankAppLink(name: name, url: $0) }
            })
        case .bankTransfer:
            return .transfer(BankTransferDetails(bankName: "Хаан банк", accountNumber: "5012 3456 78",
                                                 accountName: "Сэндап ББСБ ХХК", reference: reference))
        case .savedCard:
            return nil
        }
    }

    private static func message(for status: PaymentStatus) -> String? {
        switch status {
        case .failed:   "Банк гүйлгээг татгалзлаа. Таны данснаас мөнгө хасагдаагүй."
        case .expired:  "Төлбөрийн хүсэлтийн хугацаа дууссан. Мөнгө хасагдаагүй."
        case .reversed: "Гүйлгээ буцаагдсан."
        default:        nil
        }
    }

    private static func round(_ value: Decimal) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }
}
