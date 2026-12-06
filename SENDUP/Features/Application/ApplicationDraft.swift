import Foundation

// Pure application-flow logic: steps, draft, validation, submission building.
// No SwiftUI, no repository — unit-tested in ApplicationTests.

/// Steps of the application flow, in order (FR-059). Design-system §8 (screens 1–8 of Phase 04).
enum ApplicationStep: String, CaseIterable, Identifiable, Hashable, Sendable {
    case product, calculator, consent, identity, income, review

    var id: String { rawValue }

    var title: String {
        switch self {
        case .product:    "Бүтээгдэхүүн"
        case .calculator: "Хэмжээ ба хугацаа"
        case .consent:    "Зөвшөөрөл"
        case .identity:   "Хувийн мэдээлэл"
        case .income:     "Орлого"
        case .review:     "Хянах"
        }
    }

    /// Steps shown to the customer. When the product was chosen before the flow opened
    /// (e.g. from a Home product card), the product step is skipped.
    static func steps(productPreselected: Bool) -> [ApplicationStep] {
        productPreselected ? allCases.filter { $0 != .product } : allCases
    }
}

/// Destinations inside the flow's `NavigationStack`.
enum ApplicationRoute: Hashable, Sendable {
    case step(ApplicationStep)
    case receipt
    case tracking(applicationID: String)
}

/// Everything the customer has entered. Lives in the flow view model for the whole flow,
/// so going back never loses data.
struct ApplicationDraft: Hashable, Sendable {
    var product: LoanProduct?
    var amount: Decimal = 0
    var termMonths: Int = 0

    /// Acceptance time per consent kind. Absent = not accepted (never preselected, FR-034).
    var acceptedConsents: [ConsentKind: Date] = [:]

    var lastName = ""
    var firstName = ""
    var registerNumber = ""
    var phone = ""
    var documentIDs: [DocumentSide: String] = [:]
    var identity: IdentityVerificationResult?

    var incomeSource: IncomeSource?
    var employer = ""
    var monthlyIncome: Decimal?

    var declarationAccepted = false

    /// True once the customer has entered anything worth confirming before discarding.
    var hasUserInput: Bool {
        product != nil || !acceptedConsents.isEmpty || !registerNumber.isEmpty
            || !documentIDs.isEmpty || incomeSource != nil || monthlyIncome != nil
    }

    /// Identity counts as done when the backend says verified or still pending (FR-026).
    var isIdentityAccepted: Bool {
        switch identity?.status {
        case .verified, .pending: true
        case .failed, nil:        false
        }
    }
}

/// Fields that can carry a validation message.
enum ApplicationField: Hashable, Sendable {
    case product, amount, term
    case consents
    case lastName, firstName, registerNumber, phone, documents, identity
    case incomeSource, employer, monthlyIncome
    case declaration
}

enum ApplicationValidator {
    /// Lowest monthly income accepted by the form. Product policy decides eligibility, not this.
    static let minimumMonthlyIncome: Decimal = 1

    /// Validation messages for one step. Empty = the step may be completed (FR-061).
    static func errors(for step: ApplicationStep, draft: ApplicationDraft,
                       consents: [ConsentDocument]) -> [ApplicationField: String] {
        var errors: [ApplicationField: String] = [:]
        switch step {
        case .product:
            if draft.product == nil { errors[.product] = "Зээлийн бүтээгдэхүүн сонгоно уу." }

        case .calculator:
            guard let product = draft.product else {
                errors[.product] = "Зээлийн бүтээгдэхүүн сонгоно уу."
                break
            }
            let rules = CalculatorRules.make(for: product)
            if draft.amount < rules.minAmount || draft.amount > rules.maxAmount {
                errors[.amount] = "Дүн \(MoneyFormat.amount(rules.minAmount)) – \(MoneyFormat.amount(rules.maxAmount)) хооронд байна."
            }
            if !rules.termOptions.contains(draft.termMonths) {
                errors[.term] = "Зээлийн хугацааг сонгоно уу."
            }

        case .consent:
            let missing = consents.filter { $0.isRequired && draft.acceptedConsents[$0.kind] == nil }
            if consents.isEmpty || !missing.isEmpty {
                errors[.consents] = "Шаардлагатай зөвшөөрлүүдийг зөвшөөрнө үү."
            }

        case .identity:
            if draft.lastName.trimmed.isEmpty { errors[.lastName] = "Овгоо оруулна уу." }
            if draft.firstName.trimmed.isEmpty { errors[.firstName] = "Нэрээ оруулна уу." }
            if draft.registerNumber.isEmpty {
                errors[.registerNumber] = "Регистрийн дугаараа оруулна уу."
            } else if !isValidRegisterNumber(draft.registerNumber) {
                errors[.registerNumber] = "2 үсэг, 8 оронтой тоо байна. Жишээ нь: УБ90010112"
            }
            if !isValidPhone(draft.phone) { errors[.phone] = "Утасны дугаар 8 оронтой байна." }
            if DocumentSide.allCases.contains(where: { draft.documentIDs[$0] == nil }) {
                errors[.documents] = "Иргэний үнэмлэхний 2 талын зургийг авна уу."
            }

        case .income:
            if draft.incomeSource == nil { errors[.incomeSource] = "Орлогын эх үүсвэрээ сонгоно уу." }
            if draft.incomeSource?.requiresEmployer == true, draft.employer.trimmed.isEmpty {
                errors[.employer] = "Байгууллагын нэрийг оруулна уу."
            }
            if (draft.monthlyIncome ?? 0) < minimumMonthlyIncome {
                errors[.monthlyIncome] = "Сарын орлогоо оруулна уу."
            }

        case .review:
            for earlier in ApplicationStep.allCases where earlier != .review {
                errors.merge(Self.errors(for: earlier, draft: draft, consents: consents)) { first, _ in first }
            }
            if !draft.isIdentityAccepted { errors[.identity] = "Иргэний үнэмлэхээ баталгаажуулна уу." }
            if !draft.declarationAccepted {
                errors[.declaration] = "Мэдээлэл үнэн зөв гэдгийг баталгаажуулна уу."
            }
        }
        return errors
    }

    /// Mongolian civil register number: 2 Cyrillic letters + 8 digits ("УБ90010112").
    static func isValidRegisterNumber(_ value: String) -> Bool {
        let chars = Array(normalizedRegisterNumber(value))
        guard chars.count == 10 else { return false }
        return chars[0..<2].allSatisfy(isMongolianCyrillicLetter) && chars[2...].allSatisfy(\.isASCIIDigit)
    }

    /// Upper-cases and removes spaces. Never truncates, so an over-long entry stays invalid.
    static func normalizedRegisterNumber(_ value: String) -> String {
        String(value.uppercased().filter { !$0.isWhitespace })
    }

    static func isValidPhone(_ value: String) -> Bool {
        value.count == 8 && value.allSatisfy(\.isASCIIDigit)
    }

    private static func isMongolianCyrillicLetter(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first, c.unicodeScalars.count == 1 else { return false }
        // А–Я, Ё, Ө, Ү
        return (0x0410...0x042F).contains(scalar.value) || [0x0401, 0x04E8, 0x04AE].contains(scalar.value)
    }
}

enum ApplicationSubmissionBuilder {
    /// Builds the payload, or `nil` while anything required is missing (the review step blocks it).
    static func make(draft: ApplicationDraft, consents: [ConsentDocument], idempotencyKey: UUID,
                     now: Date = .now) -> ApplicationSubmission? {
        guard ApplicationValidator.errors(for: .review, draft: draft, consents: consents).isEmpty,
              let product = draft.product,
              let identity = draft.identity,
              let source = draft.incomeSource,
              let income = draft.monthlyIncome
        else { return nil }

        let records = consents.compactMap { document -> ConsentRecord? in
            guard let acceptedAt = draft.acceptedConsents[document.kind] else {
                // Optional consents that were not accepted are recorded as declined (FR-033).
                return document.isRequired ? nil
                    : ConsentRecord(kind: document.kind, version: document.version, accepted: false,
                                    timestamp: now)
            }
            return ConsentRecord(kind: document.kind, version: document.version, accepted: true,
                                 timestamp: acceptedAt)
        }

        return ApplicationSubmission(
            idempotencyKey: idempotencyKey, productID: product.id,
            amount: draft.amount, termMonths: draft.termMonths,
            lastName: draft.lastName.trimmed, firstName: draft.firstName.trimmed,
            registerNumber: ApplicationValidator.normalizedRegisterNumber(draft.registerNumber),
            identityReference: identity.reference, documentIDs: draft.documentIDs,
            incomeSource: source,
            employer: source.requiresEmployer ? draft.employer.trimmed : nil,
            monthlyIncome: income, consents: records)
    }
}

/// Which stepper position an application status maps to (shared with tracking).
enum ApplicationProgress {
    static func stage(for status: ApplicationStatus) -> ApplicationMilestone.Stage {
        switch status {
        case .draft, .submitted:                                   .submitted
        case .informationRequired, .verificationPending, .underReview: .review
        case .approved, .rejected, .offerExpired, .cancelled:      .decision
        case .disbursing, .disbursed, .failed:                     .disbursement
        case .unknown:                                             .submitted
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
