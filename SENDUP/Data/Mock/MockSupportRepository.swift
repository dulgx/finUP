import Foundation

/// In-memory support backend: FAQ, contact channels, and complaint tickets.
/// Submitted complaints are kept for the lifetime of the instance; resubmitting with the same
/// idempotency key returns the original ticket (FR-194).
actor MockSupportRepository: SupportRepository {
    private let outcome: MockFeatureOutcome
    private let latency: Duration
    private let failSubmissions: Bool
    private let now: Date
    private var tickets: [SupportTicket]
    private var submitted: [String: SupportTicket] = [:]
    private var nextSequence = 412

    init(outcome: MockFeatureOutcome = .loaded, latency: Duration = .milliseconds(500),
         failSubmissions: Bool = false, now: Date = .now) {
        self.outcome = outcome
        self.latency = latency
        self.failSubmissions = failSubmissions
        self.now = now
        self.tickets = outcome == .loaded ? Self.ticketFixtures(now: now) : []
    }

    static let loadError = RepositoryError(
        message: "Мэдээллийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
        reference: "SND-SUP-5C10")
    static let submitError = RepositoryError(
        message: "Хүсэлтийг илгээж чадсангүй. Таны бичсэн мэдээлэл хадгалагдсан тул дахин оролдоно уу.",
        reference: "SND-SUP-0D44")

    func loadFAQ() async throws -> [FAQItem] {
        try await Task.sleep(for: latency)
        switch outcome {
        case .failure: throw Self.loadError
        case .empty:   return []
        case .loaded:  return Self.faq
        }
    }

    func loadContact() async throws -> SupportContact {
        try await Task.sleep(for: latency / 2)
        if outcome == .failure { throw Self.loadError }
        return Self.contact
    }

    func loadTickets() async throws -> [SupportTicket] {
        try await Task.sleep(for: latency)
        if outcome == .failure { throw Self.loadError }
        return tickets.sorted { $0.createdAt > $1.createdAt }
    }

    func submitComplaint(_ draft: ComplaintDraft, idempotencyKey: String) async throws -> SupportTicket {
        try await Task.sleep(for: latency)
        if let existing = submitted[idempotencyKey] { return existing }
        if failSubmissions { throw Self.submitError }
        guard ComplaintValidation.isValid(draft), let category = draft.category else {
            throw RepositoryError(message: "Мэдээлэл дутуу байна. Талбаруудыг шалгана уу.",
                                  reference: "SND-SUP-VAL")
        }
        nextSequence += 1
        let ticket = SupportTicket(
            id: "t-\(nextSequence)", reference: String(format: "GM-2026-%06d", nextSequence),
            category: category,
            subject: draft.subject.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: now, updatedAt: now, status: .received,
            latestNote: "Бид таны хүсэлтийг хүлээн авлаа. 3 ажлын өдөрт багтаан хариу өгнө.")
        submitted[idempotencyKey] = ticket
        tickets.append(ticket)
        return ticket
    }

    // MARK: Fixtures

    static let contact = SupportContact(
        phone: "70001234", phoneDisplay: "7000-1234",
        phoneHours: "Даваа–Баасан 09:00–20:00, Бямба 10:00–16:00",
        email: "help@sendup.mn",
        branches: [
            SupportBranch(id: "b-1", name: "Төв салбар",
                          address: "Сүхбаатар дүүрэг, Энхтайваны өргөн чөлөө 15",
                          hours: ["Даваа–Баасан 09:00–18:00", "Бямба 10:00–15:00", "Ням амарна"]),
            SupportBranch(id: "b-2", name: "Зайсан салбар",
                          address: "Хан-Уул дүүрэг, Зайсангийн гудамж 8",
                          hours: ["Даваа–Баасан 10:00–19:00", "Бямба, Ням амарна"]),
        ])

    static let faq: [FAQItem] = [
        FAQItem(id: "f-1", topic: "Зээл",
                question: "Зээл авахад ямар бичиг баримт хэрэгтэй вэ?",
                answer: "Иргэний үнэмлэх болон орлогын мэдээлэл хэрэгтэй. Орлогын мэдээллийг И-Монголиа эсвэл НДШ-ийн лавлагаагаар баталгаажуулна."),
        FAQItem(id: "f-2", topic: "Зээл",
                question: "Зээлийн шийдвэр хэр хугацаанд гарах вэ?",
                answer: "Ихэвчлэн 1 ажлын өдөрт багтаан шийдвэр гарна. Нэмэлт мэдээлэл шаардлагатай бол бид мэдэгдэл илгээнэ."),
        FAQItem(id: "f-3", topic: "Зээл",
                question: "Урьдчилсан дүн гэж юу вэ?",
                answer: "Таны мэдээлэлд үндэслэн тооцсон боломжит дүн. Энэ нь эцсийн шийдвэр биш бөгөөд хүсэлтийг шалгасны дараа өөрчлөгдөж болно."),
        FAQItem(id: "f-4", topic: "Төлбөр",
                question: "Зээлийн төлөлтийг хэрхэн хийх вэ?",
                answer: "Нүүр хуудасны «Төлөлт хийх» товчийг дарж, төлөх дүн болон төлбөрийн хэрэгслээ сонгоно. Төлбөр баталгаажсаны дараа баримт гүйлгээний түүхэд харагдана."),
        FAQItem(id: "f-5", topic: "Төлбөр",
                question: "Төлбөр хугацаандаа төлөөгүй бол яах вэ?",
                answer: "Хугацаа хэтэрсэн өдрөөс эхлэн гэрээнд заасан алданги тооцогдоно. Аль болох хурдан төлөх эсвэл бидэнтэй холбогдож боломжит шийдлийн талаар зөвлөгөө аваарай."),
        FAQItem(id: "f-6", topic: "Төлбөр",
                question: "Хугацаанаас өмнө зээлээ хааж болох уу?",
                answer: "Болно. Хаах дүнг аппликейшнээс шалгаж, нэг удаагийн төлбөрөөр хаана. Урьдчилан хаах шимтгэлийн нөхцөл гэрээнд заасан байна."),
        FAQItem(id: "f-7", topic: "Аюулгүй байдал",
                question: "Утасны дугаараа хэрхэн солих вэ?",
                answer: "Профайл → Хувийн мэдээлэл хэсгээс «Утасны дугаар солих» хүсэлт илгээнэ. Шинэ дугаарыг нэг удаагийн кодоор баталгаажуулна."),
        FAQItem(id: "f-8", topic: "Аюулгүй байдал",
                question: "Утсаа гээсэн бол яах вэ?",
                answer: "Өөр төхөөрөмжөөс нэвтэрч Профайл → Идэвхтэй төхөөрөмжүүд хэсгээс тухайн утсыг гаргана уу. Эсвэл 7000-1234 дугаарт яаралтай холбогдоно уу."),
        FAQItem(id: "f-9", topic: "Бусад",
                question: "Гомдол хэрхэн гаргах вэ?",
                answer: "Тусламж → Гомдол, хүсэлт илгээх хэсгээр ангилал, гарчиг, тайлбараа бичиж илгээнэ. Илгээсний дараа лавлах дугаар өгөгдөх бөгөөд төлөвийг «Миний хүсэлтүүд» хэсгээс харна."),
        FAQItem(id: "f-10", topic: "Бусад",
                question: "Ёс зүйн зөрчлийн талаар хаана мэдэгдэх вэ?",
                answer: "Ажилтны ёс зүйн зөрчлийн талаар гомдлын «Үйлчилгээ, аппликейшн» ангиллаар эсвэл help@sendup.mn хаягаар мэдэгдэнэ үү."),
    ]

    static func ticketFixtures(now: Date) -> [SupportTicket] {
        [
            SupportTicket(id: "t-318", reference: "GM-2026-000318", category: .payment,
                          subject: "Төлбөр давхар хасагдсан",
                          createdAt: now.addingTimeInterval(-86_400 * 12),
                          updatedAt: now.addingTimeInterval(-86_400 * 10), status: .resolved,
                          latestNote: "Илүү хасагдсан дүнг таны дансанд буцаан шилжүүллээ."),
            SupportTicket(id: "t-401", reference: "GM-2026-000401", category: .service,
                          subject: "Хуулга татахад алдаа гарсан",
                          createdAt: now.addingTimeInterval(-86_400 * 2),
                          updatedAt: now.addingTimeInterval(-3_600 * 5), status: .inProgress,
                          latestNote: nil),
        ]
    }
}
