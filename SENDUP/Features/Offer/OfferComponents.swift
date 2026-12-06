import SwiftUI

// Small building blocks shared by the offer, contract, and disbursement screens.
// Kept private to the feature; promote to DesignSystem only once another feature needs them.

/// Label on the left, amount on the right; stacks vertically at accessibility sizes (§3).
struct OfferAmountRow: View {
    let label: String
    let value: Decimal
    var detail: String?
    var emphasized = false
    var signedNegative = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppSpacing.sm))
        layout {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(label)
                    .font(emphasized ? AppTypography.body.weight(.semibold) : AppTypography.body)
                    .foregroundStyle(AppColors.textPrimary)
                if let detail {
                    Text(detail)
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: AppSpacing.xs) }
            AmountView(value: signedNegative ? -value : value,
                       font: emphasized ? AppTypography.cardTitle : AppTypography.body,
                       signed: signedNegative)
                .fixedSize()
        }
        .padding(.vertical, AppSpacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(MoneyFormat.spoken(value, hidden: hideBalances))")
    }
}

/// A key term tile for a `BentoRow` ("ХУГАЦАА · 12 сар").
struct OfferTermTile: View {
    let label: String
    let value: String
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: label)
            Text(value)
                .financialFont(AppTypography.metric)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let caption {
                Text(caption)
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .bentoCard()
        .accessibilityElement(children: .combine)
    }
}

/// Square checkbox with a 44 pt target. Required items are marked in text, not color only.
struct ConsentCheckboxRow: View {
    let text: String
    let isOn: Bool
    var isRequired = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: AppIconSize.lg))
                    .foregroundStyle(isOn ? AppColors.primaryText : AppColors.textSecondary)
                    .frame(width: AppIconSize.xl, height: AppIconSize.xl)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(text)
                        .font(AppTypography.body)
                        .foregroundStyle(AppColors.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(isRequired ? "Заавал" : "Заавал биш")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: AppHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue(isOn ? "Тэмдэглэсэн" : "Тэмдэглээгүй")
        .accessibilityHint(isRequired ? "Заавал тэмдэглэнэ" : "")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

/// Large icon + title + message at the top of a result screen.
struct OfferResultHeader: View {
    let systemImage: String
    let tone: StatusTone
    let title: String
    let message: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: AppIconSize.xl * 2, weight: .semibold))
                .foregroundStyle(tone.colors.text)
                .frame(width: 88, height: 88)
                .background(tone.colors.tint, in: Circle())
                .symbolEffect(.bounce, value: reduceMotion ? false : appeared)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.heroTitle)
                .foregroundStyle(AppColors.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppSpacing.lg)
        .onAppear { appeared = true }
    }
}

/// "Label · value" metadata row (reference, date, account).
struct OfferInfoRow: View {
    let label: String
    let value: String
    var monospaced = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                labelText
                Spacer(minLength: AppSpacing.sm)
                valueText.multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                labelText
                valueText
            }
        }
        .padding(.vertical, AppSpacing.xxs)
        .accessibilityElement(children: .combine)
    }

    private var labelText: some View {
        Text(label)
            .font(AppTypography.supporting)
            .foregroundStyle(AppColors.textSecondary)
    }

    private var valueText: some View {
        Text(value)
            .font(monospaced ? AppTypography.supporting.monospaced() : AppTypography.supporting.weight(.semibold))
            .foregroundStyle(AppColors.textPrimary)
            .monospacedDigit()
            .textSelection(.enabled)
    }
}

/// Inline notice card in a status tone (icon + text, never color alone).
struct OfferNotice: View {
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
        .bentoCard(background: tone.colors.tint)
        .accessibilityElement(children: .combine)
    }
}

/// Full date + time in the app's Mongolian style: "2026 оны 12-р сарын 6, 14:05".
enum OfferDateText {
    static func dateTime(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return "\(c.year ?? 0) оны \(c.month ?? 0)-р сарын \(c.day ?? 0), "
            + String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
