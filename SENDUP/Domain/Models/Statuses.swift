import Foundation

// Backend status models. Spec: docs/functional-requirements.md §9
// The backend is the source of truth. These enums only mirror the API states the app knows.

/// A status that decodes unknown API values to `.unknown` instead of failing the whole response.
/// The backend may add states before the app is updated; one new state must not break a screen.
protocol ForwardCompatibleStatus: RawRepresentable, CaseIterable, Decodable, Sendable
where RawValue == String {
    static var unknown: Self { get }
}

extension ForwardCompatibleStatus {
    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .unknown
    }
}

/// FR §9.1
enum ApplicationStatus: String, ForwardCompatibleStatus {
    case draft
    case informationRequired = "information_required"
    case submitted
    case verificationPending = "verification_pending"
    case underReview = "under_review"
    case approved
    case rejected
    case offerExpired = "offer_expired"
    case cancelled
    case disbursing
    case disbursed
    case failed
    case unknown
}

/// FR §9.2
enum LoanStatus: String, ForwardCompatibleStatus {
    case active
    case dueSoon = "due_soon"
    case partiallyPaid = "partially_paid"
    case overdue
    case settlementPending = "settlement_pending"
    case closed
    case restructured
    case writtenOff = "written_off"
    case unknown
}

/// FR §9.3
enum PaymentStatus: String, ForwardCompatibleStatus {
    case created
    case pending
    case processing
    case succeeded
    case failed
    case expired
    case reversed
    case refunded
    case unknown

    /// Only a backend-confirmed `succeeded` counts as paid (FR-141, BR-008).
    var isConfirmedPaid: Bool { self == .succeeded }

    /// A retry is only safe once the outcome is known (FR-143, AC-10).
    var allowsRetry: Bool {
        switch self {
        case .failed, .expired: true
        default: false
        }
    }
}
