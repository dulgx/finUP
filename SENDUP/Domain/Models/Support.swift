import Foundation

// Help, support, and complaints. Spec: docs/functional-requirements.md §7.21

// MARK: - FAQ

struct FAQItem: Identifiable, Hashable, Sendable {
    let id: String
    let topic: String
    let question: String
    let answer: String
}

/// Case- and diacritic-insensitive FAQ search for Mongolian Cyrillic (FR-181).
///
/// Customers often type without a Mongolian keyboard layout, so the Mongolian-only letters
/// fold to their Russian-layout neighbours: `ө → о`, `ү → у`; `ё → е` and `й → и` fold via
/// Unicode diacritic removal. Every query word must appear somewhere in the item.
enum FAQSearch {
    static func normalize(_ text: String) -> String {
        let folded = text
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .lowercased()
        var result = ""
        result.reserveCapacity(folded.count)
        for scalar in folded.unicodeScalars {
            switch scalar {
            case "ө": result.unicodeScalars.append("о")
            case "ү": result.unicodeScalars.append("у")
            case "ё": result.unicodeScalars.append("е")
            case "й": result.unicodeScalars.append("и")
            default:  result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    static func tokens(_ query: String) -> [String] {
        normalize(query).split(whereSeparator: { $0.isWhitespace || $0.isPunctuation }).map(String.init)
    }

    /// Items whose question, answer, or topic contain every query word.
    /// Question matches are listed first; original order is otherwise preserved.
    static func filter(_ items: [FAQItem], query: String) -> [FAQItem] {
        let words = tokens(query)
        guard !words.isEmpty else { return items }

        var inQuestion: [FAQItem] = []
        var elsewhere: [FAQItem] = []
        for item in items {
            let question = normalize(item.question)
            let haystack = question + " " + normalize(item.answer) + " " + normalize(item.topic)
            guard words.allSatisfy({ haystack.contains($0) }) else { continue }
            if words.allSatisfy({ question.contains($0) }) {
                inQuestion.append(item)
            } else {
                elsewhere.append(item)
            }
        }
        return inQuestion + elsewhere
    }
}

// MARK: - Contact

struct SupportBranch: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let address: String
    /// Customer-facing hours, e.g. "Даваа–Баасан 09:00–18:00".
    let hours: [String]
}

struct SupportContact: Hashable, Sendable {
    /// Dialable number, digits only (used for `tel:`).
    let phone: String
    /// Display form, e.g. "7000-1234".
    let phoneDisplay: String
    let phoneHours: String
    let email: String
    let branches: [SupportBranch]
}

// MARK: - Complaints and support requests

enum ComplaintCategory: String, CaseIterable, Identifiable, Sendable {
    case loan
    case payment
    case application
    case service
    case privacy
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .loan:        "Зээл, гэрээ"
        case .payment:     "Төлбөр, гүйлгээ"
        case .application: "Зээлийн хүсэлт"
        case .service:     "Үйлчилгээ, аппликейшн"
        case .privacy:     "Хувийн мэдээлэл"
        case .other:       "Бусад"
        }
    }
}

struct ComplaintDraft: Hashable, Sendable {
    var category: ComplaintCategory?
    var subject = ""
    var description = ""
    /// File names only — the upload pipeline arrives with the document service (FR-187).
    var attachmentNames: [String] = []
}

enum ComplaintField: Hashable, Sendable, CaseIterable {
    case category, subject, description
}

/// Pure validation for the complaint form (FR-183, FR-186).
enum ComplaintValidation {
    static let subjectMinimum = 3
    static let subjectLimit = 80
    static let descriptionMinimum = 20
    static let descriptionLimit = 1000
    static let attachmentLimit = 3

    /// Problems keyed by field; empty when the draft can be submitted.
    static func issues(_ draft: ComplaintDraft) -> [ComplaintField: String] {
        var issues: [ComplaintField: String] = [:]
        if draft.category == nil {
            issues[.category] = "Ангилал сонгоно уу."
        }
        let subject = draft.subject.trimmingCharacters(in: .whitespacesAndNewlines)
        if subject.count < subjectMinimum {
            issues[.subject] = "Гарчиг дор хаяж \(subjectMinimum) тэмдэгт байна."
        } else if subject.count > subjectLimit {
            issues[.subject] = "Гарчиг \(subjectLimit) тэмдэгтээс хэтрэхгүй."
        }
        let description = draft.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if description.count < descriptionMinimum {
            issues[.description] = "Дэлгэрэнгүй тайлбар дор хаяж \(descriptionMinimum) тэмдэгт байна."
        } else if description.count > descriptionLimit {
            issues[.description] = "Тайлбар \(descriptionLimit) тэмдэгтээс хэтрэхгүй."
        }
        return issues
    }

    static func isValid(_ draft: ComplaintDraft) -> Bool { issues(draft).isEmpty }

    /// Characters left before the description limit (may be negative for pasted text).
    static func remaining(_ description: String) -> Int {
        descriptionLimit - description.count
    }

    /// Hard cap used by text inputs so typing stops at the limit.
    static func clamped(_ text: String, to limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) : text
    }
}

enum SupportTicketStatus: String, ForwardCompatibleStatus {
    case received
    case inProgress = "in_progress"
    case awaitingCustomer = "awaiting_customer"
    case resolved
    case closed
    case unknown
}

/// A submitted complaint or support request (FR-184, FR-185).
struct SupportTicket: Identifiable, Hashable, Sendable {
    let id: String
    /// Customer-visible reference number.
    let reference: String
    let category: ComplaintCategory
    let subject: String
    let createdAt: Date
    let updatedAt: Date
    let status: SupportTicketStatus
    /// Latest customer-facing note from the support team, if any.
    let latestNote: String?
}
