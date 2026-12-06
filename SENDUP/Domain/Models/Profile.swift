import Foundation

// Profile, security, and preferences.
// Spec: docs/functional-requirements.md §7.20, docs/design-system.md §7 (Module: Profile)

/// Identity verification (KYC) state shown in the profile header (FR §7.3).
enum VerificationStatus: String, ForwardCompatibleStatus {
    case verified
    case pending
    case notVerified = "not_verified"
    case unknown
}

struct CustomerProfile: Hashable, Sendable {
    let id: String
    let lastName: String
    let firstName: String
    /// Raw phone as returned by the API. Always display through `PhoneMasking`.
    let phone: String
    let email: String?
    /// Already masked by the backend (e.g. "УБ••••••12"); the app never receives the full register number.
    let registerNumberMasked: String
    let address: String?
    let verification: VerificationStatus

    /// "Болд Бат" — Mongolian order is family (father's) name, then given name.
    var fullName: String { "\(lastName) \(firstName)" }

    /// Avatar initials: "ББ" for "Болд Бат".
    var initials: String {
        [lastName.first, firstName.first].compactMap { $0 }.map { String($0).uppercased() }.joined()
    }
}

/// A device signed in to the customer's account (design-system.md §7: trusted devices / sessions).
struct TrustedDevice: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let model: String
    let lastActiveAt: Date
    let location: String?
    let isCurrent: Bool
}

/// Notification categories the customer can see in preferences (FR-170).
enum NotificationPreferenceKind: String, CaseIterable, Sendable {
    case paymentReminders = "payment_reminders"
    case applicationUpdates = "application_updates"
    case transactionAlerts = "transaction_alerts"
    case serviceNews = "service_news"
    case marketing
}

struct NotificationPreference: Identifiable, Hashable, Sendable {
    let kind: NotificationPreferenceKind
    var isEnabled: Bool
    /// Servicing notices the customer cannot turn off ("where policy permits", FR-170).
    let isMandatory: Bool

    var id: NotificationPreferenceKind { kind }
}

struct LegalDocument: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let version: String
    let effectiveDate: Date
    /// Plain-text summary until the document service is integrated.
    let summary: String
}

enum ContactChangeKind: String, Sendable, CaseIterable {
    case phone, email
}

struct ProfileSnapshot: Hashable, Sendable {
    var profile: CustomerProfile
    var devices: [TrustedDevice]
    var notificationPreferences: [NotificationPreference]
    var legalDocuments: [LegalDocument]
}

// MARK: - Phone masking (pure, unit-tested)

/// Masks a phone number for display: `99112233` → `+976 99•• ••33`.
/// Only the first two and last two digits of a Mongolian 8-digit number stay visible.
enum PhoneMasking {
    static let bullet: Character = "•"
    static let countryCode = "976"

    static func masked(_ raw: String) -> String {
        var digits = raw.filter { $0.isASCII && $0.isNumber }
        if digits.count == 11, digits.hasPrefix(countryCode) { digits.removeFirst(3) }
        guard !digits.isEmpty else { return "" }

        if digits.count == 8 {
            let chars = Array(digits)
            let bullets = String(repeating: bullet, count: 2)
            return "+\(countryCode) \(chars[0])\(chars[1])\(bullets) \(bullets)\(chars[6])\(chars[7])"
        }
        // Unknown format: reveal at most the last two digits, and never the whole number.
        let visible = min(2, max(digits.count - 2, 0))
        return String(repeating: bullet, count: digits.count - visible) + digits.suffix(visible)
    }
}
