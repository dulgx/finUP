import SwiftUI

// Status badges. Spec: docs/design-system.md §6.6
// Every status = tone color + icon + label. Never color alone.

enum StatusTone: Sendable, CaseIterable {
    case success, warning, danger, info, neutral

    var colors: AppColors.Status {
        switch self {
        case .success: AppColors.success
        case .warning: AppColors.warning
        case .danger:  AppColors.danger
        case .info:    AppColors.info
        case .neutral: AppColors.neutral
        }
    }
}

struct BadgeStatus: Hashable, Sendable {
    let label: String
    let systemImage: String
    let tone: StatusTone
}

struct StatusBadge: View {
    let status: BadgeStatus
    @Environment(\.onBrandSurface) private var onBrand

    var body: some View {
        HStack(spacing: AppSpacing.xxs + 2) {
            Image(systemName: status.systemImage)
                .accessibilityHidden(true)
            // A status label is never truncated: in a narrow column it wraps instead (FR-128).
            Text(status.label)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(AppTypography.caption.weight(.semibold))
        // On brand green a pale tone tint disappears: use a navy pill with mint text instead.
        // The tone still reads through the icon and label.
        .foregroundStyle(onBrand ? AppColors.mint : status.tone.colors.text)
        .padding(.horizontal, AppSpacing.sm - 2)
        .padding(.vertical, AppSpacing.xxs + 2)
        .background(onBrand ? AppColors.textOnPrimary : status.tone.colors.tint, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.label)
    }
}

extension StatusBadge {
    init(_ application: ApplicationStatus) { self.init(status: application.badge) }
    init(_ loan: LoanStatus) { self.init(status: loan.badge) }
    init(_ payment: PaymentStatus) { self.init(status: payment.badge) }
}

// MARK: - Domain → badge mapping (labels from FR §9)

private let unknownBadge = BadgeStatus(label: "Тодорхойгүй", systemImage: "questionmark.circle.fill", tone: .neutral)

extension ApplicationStatus {
    var badge: BadgeStatus {
        switch self {
        case .draft:               .init(label: "Ноорог", systemImage: "doc.fill", tone: .neutral)
        case .informationRequired: .init(label: "Нэмэлт мэдээлэл шаардлагатай", systemImage: "exclamationmark.bubble.fill", tone: .warning)
        case .submitted:           .init(label: "Илгээсэн", systemImage: "paperplane.fill", tone: .info)
        case .verificationPending: .init(label: "Баталгаажуулж байна", systemImage: "hourglass", tone: .info)
        case .underReview:         .init(label: "Шалгаж байна", systemImage: "magnifyingglass.circle.fill", tone: .info)
        case .approved:            .init(label: "Батлагдсан", systemImage: "checkmark.circle.fill", tone: .success)
        case .rejected:            .init(label: "Татгалзсан", systemImage: "xmark.circle.fill", tone: .danger)
        case .offerExpired:        .init(label: "Саналын хугацаа дууссан", systemImage: "clock.badge.xmark.fill", tone: .neutral)
        case .cancelled:           .init(label: "Цуцлагдсан", systemImage: "minus.circle.fill", tone: .neutral)
        case .disbursing:          .init(label: "Олголт хийгдэж байна", systemImage: "arrow.down.circle.fill", tone: .info)
        case .disbursed:           .init(label: "Олгогдсон", systemImage: "checkmark.seal.fill", tone: .success)
        case .failed:              .init(label: "Алдаа гарсан", systemImage: "exclamationmark.circle.fill", tone: .danger)
        case .unknown:             unknownBadge
        }
    }
}

extension LoanStatus {
    var badge: BadgeStatus {
        switch self {
        case .active:            .init(label: "Идэвхтэй", systemImage: "circle.fill", tone: .info)
        case .dueSoon:           .init(label: "Төлөх хугацаа ойртсон", systemImage: "clock.fill", tone: .warning)
        case .partiallyPaid:     .init(label: "Хэсэгчлэн төлсөн", systemImage: "chart.pie.fill", tone: .info)
        case .overdue:           .init(label: "Хугацаа хэтэрсэн", systemImage: "exclamationmark.triangle.fill", tone: .danger)
        case .settlementPending: .init(label: "Хаалт хүлээгдэж байна", systemImage: "hourglass", tone: .warning)
        case .closed:            .init(label: "Хаагдсан", systemImage: "checkmark.circle.fill", tone: .neutral)
        case .restructured:      .init(label: "Нөхцөл өөрчлөгдсөн", systemImage: "arrow.triangle.2.circlepath", tone: .info)
        // FR §9.2: customer-facing wording for written_off must be approved by Compliance.
        // Placeholder until approved wording is supplied.
        case .writtenOff:        .init(label: "Дэлгэрэнгүйг харна уу", systemImage: "info.circle.fill", tone: .neutral)
        case .unknown:           unknownBadge
        }
    }
}

extension PaymentStatus {
    var badge: BadgeStatus {
        switch self {
        case .created:    .init(label: "Үүсгэсэн", systemImage: "doc.badge.plus", tone: .neutral)
        case .pending:    .init(label: "Хүлээгдэж байна", systemImage: "clock.fill", tone: .warning)
        case .processing: .init(label: "Боловсруулж байна", systemImage: "arrow.triangle.2.circlepath", tone: .info)
        case .succeeded:  .init(label: "Амжилттай", systemImage: "checkmark.circle.fill", tone: .success)
        case .failed:     .init(label: "Амжилтгүй", systemImage: "exclamationmark.circle.fill", tone: .danger)
        case .expired:    .init(label: "Хугацаа дууссан", systemImage: "clock.badge.xmark.fill", tone: .neutral)
        case .reversed:   .init(label: "Буцаагдсан", systemImage: "arrow.uturn.backward.circle.fill", tone: .warning)
        case .refunded:   .init(label: "Буцаан олгосон", systemImage: "arrow.uturn.left.circle.fill", tone: .info)
        case .unknown:    unknownBadge
        }
    }
}
