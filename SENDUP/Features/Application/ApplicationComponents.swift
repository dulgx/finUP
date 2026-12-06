import SwiftUI

// Small building blocks shared by the application steps.

/// "Label ............ ≈ 1,240,000 ₮" — one line of a cost breakdown.
/// Uses `AmountDisplay`, so provenance (≈, secondary color) and discreet mode match `AmountView`.
struct BreakdownRow: View {
    let label: String
    let value: Decimal
    var provenance: AmountProvenance? = .estimated
    var emphasized = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        let display = AmountDisplay(value: value, provenance: provenance, signed: false, masked: hideBalances)
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
            Text(label)
                .font(emphasized ? AppTypography.body.weight(.semibold) : AppTypography.body)
                .foregroundStyle(AppColors.textPrimary)
            Spacer(minLength: AppSpacing.xs)
            Text(display.text)
                .financialFont(emphasized ? AppTypography.body.weight(.semibold) : AppTypography.body)
                .foregroundStyle(emphasized ? AppColors.textPrimary : AppColors.textSecondary)
                .multilineTextAlignment(.trailing)
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(display.spokenText)")
    }
}

/// "Label ........ value" for plain text values on the review step.
struct SummaryRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                labelText
                Spacer(minLength: AppSpacing.xs)
                valueText.multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                labelText
                valueText
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var labelText: some View {
        Text(label).font(AppTypography.supporting).foregroundStyle(AppColors.textSecondary)
    }

    private var valueText: some View {
        Text(value).font(AppTypography.body.weight(.semibold)).foregroundStyle(AppColors.textPrimary)
    }
}

/// Tinted notice with icon + title + message (status by icon and text, never color alone).
struct NoticeCard: View {
    let tone: StatusTone
    let systemImage: String
    let title: String
    var message: String?

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(tone.colors.text)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(title)
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(tone.colors.text)
                if let message {
                    Text(message)
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.md)
        .background(tone.colors.tint, in: AppRadius.shape(AppRadius.lg))
        .accessibilityElement(children: .combine)
    }
}

/// Section header with a trailing "Засах" (edit) action.
struct EditableSectionHeader: View {
    let title: String
    var systemImage: String?
    let onEdit: () -> Void

    var body: some View {
        HStack {
            BentoCardHeader(title: title, systemImage: systemImage)
            Spacer()
            Button("Засах", action: onEdit)
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(minWidth: AppHitTarget.minimum, minHeight: AppHitTarget.minimum)
                .accessibilityLabel("\(title) засах")
        }
    }
}

/// The non-binding estimate disclaimer (FR-053, AC-03). Same wording everywhere.
struct EstimateDisclaimer: View {
    var estimatedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
            Text("Энэ бол урьдчилсан тооцоо бөгөөд зээлийн санал биш. Эцсийн хүү, шимтгэл, төлөлтийн "
                 + "хуваарийг хүсэлтийг шийдвэрлэсний дараа зээлийн санал дээр баталгаажуулна.")
                .fixedSize(horizontal: false, vertical: true)
            if let estimatedAt {
                Text("Тооцоолсон: \(AsOfLabel.format(estimatedAt))")
                    .monospacedDigit()
            }
        }
        .font(AppTypography.footnote)
        .foregroundStyle(AppColors.textSecondary)
    }
}
