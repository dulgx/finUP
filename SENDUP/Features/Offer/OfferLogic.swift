import Foundation

// Pure, unit-tested logic for the offer → contract → disbursement flow.
// Views and view models only read from these; nothing here touches SwiftUI.

// MARK: - Offer expiry (FR-095, AC-05)

enum OfferExpiry {
    enum Urgency: Hashable, Sendable {
        /// More than an hour left.
        case normal
        /// One hour or less — shown with the warning tone.
        case soon
        case expired
    }

    static let soonThreshold: TimeInterval = 3_600

    static func urgency(expiresAt: Date, now: Date) -> Urgency {
        let left = expiresAt.timeIntervalSince(now)
        if left <= 0 { return .expired }
        return left <= soonThreshold ? .soon : .normal
    }

    /// An offer without an expiry is always acceptable; otherwise it must not have expired.
    static func isAcceptable(expiresAt: Date?, now: Date) -> Bool {
        guard let expiresAt else { return true }
        return expiresAt > now
    }

    /// "1 өдөр 23 цаг үлдсэн" · "5 цаг 4 минут үлдсэн" · "09:59 үлдсэн" · "Хугацаа дууссан".
    /// Seconds are shown only in the last hour, where they matter.
    static func countdownText(expiresAt: Date, now: Date) -> String {
        let total = Int(expiresAt.timeIntervalSince(now).rounded(.down))
        guard total > 0 else { return "Хугацаа дууссан" }
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        if days > 0 {
            return hours > 0 ? "\(days) өдөр \(hours) цаг үлдсэн" : "\(days) өдөр үлдсэн"
        }
        if hours > 0 {
            return minutes > 0 ? "\(hours) цаг \(minutes) минут үлдсэн" : "\(hours) цаг үлдсэн"
        }
        return String(format: "%02d:%02d үлдсэн", minutes, seconds)
    }

    /// VoiceOver form — no ticking seconds: "9 минут үлдсэн".
    static func spokenCountdown(expiresAt: Date, now: Date) -> String {
        let total = Int(expiresAt.timeIntervalSince(now).rounded(.down))
        guard total > 0 else { return "Хугацаа дууссан" }
        if total < 3_600 {
            let minutes = max(1, Int((Double(total) / 60).rounded(.up)))
            return "\(minutes) минут үлдсэн"
        }
        return countdownText(expiresAt: expiresAt, now: now)
    }

    /// "12-р сарын 8, 18:00 хүртэл хүчинтэй" (calendar components; see `AsOfLabel.format`).
    static func deadlineText(expiresAt: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: expiresAt)
        let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        return "\(c.month ?? 0)-р сарын \(c.day ?? 0), \(time) хүртэл хүчинтэй"
    }
}

// MARK: - One-time code

enum OTPCode {
    static let defaultLength = 6

    /// Keeps digits only (pasted "123 456", "12-34-56", full-width digits are normalized away)
    /// and truncates to `length`.
    static func sanitize(_ input: String, length: Int = defaultLength) -> String {
        String(input.filter { $0.isASCII && $0.isNumber }.prefix(length))
    }

    static func isComplete(_ code: String, length: Int = defaultLength) -> Bool {
        code.count == length && code.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// Customer message for a wrong code.
    static func invalidMessage(attemptsRemaining: Int) -> String {
        attemptsRemaining > 0
            ? "Код буруу байна. \(attemptsRemaining) оролдлого үлдлээ."
            : "Код буруу байна."
    }
}

/// When the customer may ask for a new code. Derived from dates so it survives view reloads
/// and needs no running timer — the view re-reads it once per second.
struct ResendTimer: Hashable, Sendable {
    let availableAt: Date

    func secondsRemaining(at now: Date) -> Int {
        max(0, Int(availableAt.timeIntervalSince(now).rounded(.up)))
    }

    func canResend(at now: Date) -> Bool { secondsRemaining(at: now) == 0 }

    /// "Дахин илгээх" / "Дахин илгээх (0:45)"
    func label(at now: Date) -> String {
        let left = secondsRemaining(at: now)
        guard left > 0 else { return "Код дахин илгээх" }
        return String(format: "Код дахин илгээх (%d:%02d)", left / 60, left % 60)
    }
}

// MARK: - Contract signing gate (FR-101, FR-102)

/// Signing is allowed only after the contract was read (scrolled to the end, or explicitly
/// confirmed) and every required acknowledgement is checked. Optional consents never block it.
struct ContractSigningGate: Hashable, Sendable {
    var reachedEnd = false
    var confirmedRead = false
    var accepted: Set<String> = []
    let required: Set<String>

    var documentRead: Bool { reachedEnd || confirmedRead }
    var missingConsents: Set<String> { required.subtracting(accepted) }
    var canSign: Bool { documentRead && missingConsents.isEmpty }

    /// Hint under a disabled Sign button (§6.1: disabled buttons explain why).
    var blockingReason: String? {
        if !documentRead { return "Гэрээг эцэс хүртэл уншина уу." }
        if !missingConsents.isEmpty { return "Заавал тэмдэглэх зөвшөөрлүүдийг тэмдэглэнэ үү." }
        return nil
    }

    mutating func toggle(_ id: String) {
        // Consents can't be given before the document is read.
        guard documentRead else { return }
        if accepted.contains(id) { accepted.remove(id) } else { accepted.insert(id) }
    }
}

// MARK: - Disbursement status (FR-110, FR-112, AC-07)

extension DisbursementStatus {
    /// Only the backend-confirmed `disbursed` state is shown as completed (AC-07).
    var isConfirmedSuccess: Bool { self == .disbursed }

    /// The app stops polling once the outcome is known.
    var isTerminal: Bool { self == .disbursed || self == .failed }

    var badge: BadgeStatus {
        switch self {
        case .pending:    .init(label: "Хүлээгдэж байна", systemImage: "clock.fill", tone: .warning)
        case .processing: .init(label: "Боловсруулж байна", systemImage: "arrow.triangle.2.circlepath", tone: .info)
        case .disbursed:  .init(label: "Олгогдсон", systemImage: "checkmark.seal.fill", tone: .success)
        case .failed:     .init(label: "Амжилтгүй", systemImage: "exclamationmark.circle.fill", tone: .danger)
        case .unknown:    .init(label: "Тодорхойгүй", systemImage: "questionmark.circle.fill", tone: .neutral)
        }
    }

    var title: String {
        switch self {
        case .pending:    "Олголтын хүсэлт хүлээн авлаа"
        case .processing: "Олголт хийгдэж байна"
        case .disbursed:  "Зээл олгогдлоо"
        case .failed:     "Олголт амжилтгүй боллоо"
        case .unknown:    "Төлөв тодорхойгүй байна"
        }
    }

    /// Never claims money moved unless it did (FR-112).
    var message: String {
        switch self {
        case .pending:
            "Таны хүсэлт дараалалд орлоо. Энэ хуудсыг хаасан ч олголт үргэлжилнэ."
        case .processing:
            "Банк руу шилжүүлж байна. Ихэвчлэн хэдэн минут болно."
        case .disbursed:
            "Мөнгө таны дансанд шилжлээ."
        case .failed:
            "Мөнгө таны дансанд шилжээгүй. Таны зээлийн гэрээ хүчинтэй хэвээр байна."
        case .unknown:
            "Олголтын төлөвийг шалгаж байна. Мөнгө шилжсэн эсэхийг баталгаажтал хүлээнэ үү."
        }
    }

    /// Mirrors the application status the rest of the app shows (FR §9.1).
    var applicationStatus: ApplicationStatus {
        switch self {
        case .pending, .processing: .disbursing
        case .disbursed:            .disbursed
        case .failed:               .failed
        case .unknown:              .disbursing
        }
    }
}

/// Three-step tracker: Хүлээгдэж байна → Боловсруулж байна → Олгогдсон.
enum DisbursementProgress {
    enum StepState: Hashable, Sendable { case done, current, upcoming, failed }

    struct Step: Hashable, Sendable, Identifiable {
        let id: Int
        let title: String
        let state: StepState
    }

    static let titles = ["Хүлээн авсан", "Боловсруулж байна", "Олгогдсон"]

    static func steps(for status: DisbursementStatus) -> [Step] {
        let states: [StepState] = switch status {
        case .pending:    [.current, .upcoming, .upcoming]
        case .processing: [.done, .current, .upcoming]
        case .disbursed:  [.done, .done, .done]
        case .failed:     [.done, .failed, .upcoming]
        case .unknown:    [.done, .current, .upcoming]
        }
        return zip(titles.indices, states).map { Step(id: $0, title: titles[$0], state: $1) }
    }
}
