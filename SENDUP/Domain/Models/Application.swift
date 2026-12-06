import Foundation

// Loan application models. Spec: docs/functional-requirements.md §7.3–7.10, §9.1, §12
// The backend creates the application, decides, and owns every status (FR-058, FR-082, BR-006).
// `LoanProduct` and `ApplicationSummary` live in Dashboard.swift and are reused here.

// MARK: - Setup

/// Everything the application flow needs before the customer starts typing.
struct ApplicationSetup: Hashable, Sendable {
    /// Products the backend makes available to this customer (FR-041).
    let products: [LoanProduct]
    /// Data already on the customer's account, used to prefill (FR-060).
    let profile: ApplicantPrefill
    /// Consent texts in their current versions (FR-032, FR-033, FR-037).
    let consents: [ConsentDocument]
}

struct ApplicantPrefill: Hashable, Sendable {
    let lastName: String
    let firstName: String
    /// Mongolian civil register number, e.g. "УБ90010112". Empty until the customer provides it.
    let registerNumber: String
    /// Verified at registration by OTP — shown read-only in the application.
    let phone: String
}

// MARK: - Consent (FR §7.4)

enum ConsentKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    /// Processing personal data for the loan application.
    case dataProcessing = "data_processing"
    /// Requesting the customer's credit information from the credit bureau (FR-076).
    case creditBureau = "credit_bureau"
    /// Optional marketing — kept separate from required consents (BR-014).
    case marketing

    var id: String { rawValue }
    var isRequired: Bool { self != .marketing }
}

/// One consent text. Each consent is presented and recorded separately (FR-033).
struct ConsentDocument: Identifiable, Hashable, Sendable {
    let kind: ConsentKind
    let version: String
    let title: String
    /// Plain-language summary, always visible.
    let summary: String
    /// Full text, available on the same screen (FR-032).
    let body: String

    var id: ConsentKind { kind }
    var isRequired: Bool { kind.isRequired }
}

/// What the backend stores for each consent (FR-033): type, version, timestamp, outcome.
struct ConsentRecord: Hashable, Sendable {
    let kind: ConsentKind
    let version: String
    let accepted: Bool
    let timestamp: Date
}

// MARK: - Identity (FR §7.3)

enum DocumentSide: String, CaseIterable, Identifiable, Hashable, Sendable {
    case front, back

    var id: String { rawValue }

    var title: String {
        switch self {
        case .front: "Нүүр тал"
        case .back:  "Ар тал"
        }
    }
}

/// Result of identity verification **as returned by the backend** (FR-026, AC-02).
/// A client-side callback alone never produces `.verified`.
enum IdentityVerificationStatus: Hashable, Sendable {
    case pending
    case verified
    /// Approved customer-facing reason and retry guidance (FR-027).
    case failed(reason: String)
}

struct IdentityVerificationResult: Hashable, Sendable {
    /// Provider / backend reference recorded for the attempt (AC-02).
    let reference: String
    let status: IdentityVerificationStatus
}

// MARK: - Income (FR §7.8)

enum IncomeSource: String, CaseIterable, Identifiable, Hashable, Sendable {
    case salary
    case business
    case selfEmployed = "self_employed"
    case pension
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .salary:       "Цалин"
        case .business:     "Бизнесийн орлого"
        case .selfEmployed: "Хувиараа хөдөлмөр эрхлэгч"
        case .pension:      "Тэтгэвэр"
        case .other:        "Бусад"
        }
    }

    /// Whether an employer / business name is collected (FR-070: only what is required).
    var requiresEmployer: Bool { self == .salary || self == .business }
}

// MARK: - Submission (FR §7.7)

/// The payload sent once the customer explicitly submits (FR-065).
struct ApplicationSubmission: Hashable, Sendable {
    /// Same key for every retry of the same draft, so the backend creates one application (FR-064, AC-04).
    let idempotencyKey: UUID
    let productID: String
    let amount: Decimal
    let termMonths: Int
    let lastName: String
    let firstName: String
    let registerNumber: String
    let identityReference: String
    let documentIDs: [DocumentSide: String]
    let incomeSource: IncomeSource
    let employer: String?
    let monthlyIncome: Decimal
    let consents: [ConsentRecord]
}

/// Submission receipt: reference + timestamp (FR-066).
struct ApplicationReceipt: Hashable, Sendable {
    let summary: ApplicationSummary
    let submittedAt: Date
}

// MARK: - Tracking (FR §7.10)

/// Customer-relevant milestone with its timestamp (FR-085).
struct ApplicationMilestone: Identifiable, Hashable, Sendable {
    enum Stage: Int, CaseIterable, Hashable, Sendable {
        case submitted, review, decision, contract, disbursement

        var title: String {
            switch self {
            case .submitted:    "Илгээсэн"
            case .review:       "Шалгаж байна"
            case .decision:     "Шийдвэр"
            case .contract:     "Гэрээ"
            case .disbursement: "Олголт"
            }
        }
    }

    enum State: Hashable, Sendable {
        case done, current, upcoming
        /// The customer must act or something went wrong at this stage.
        case attention
    }

    let stage: Stage
    let state: State
    /// When the stage was reached, as recorded by the backend. `nil` for upcoming stages.
    let date: Date?

    var id: Stage { stage }
}

struct ApplicationDetail: Hashable, Sendable {
    let summary: ApplicationSummary
    let submittedAt: Date
    let milestones: [ApplicationMilestone]
    /// Freshness of the status (BR-012).
    let asOf: Date
}
