import SwiftUI
import UIKit

// Small building blocks shared by the Repayment and Transactions features.
// Kept in the feature folder (not DesignSystem) until they are promoted.

/// "Label ……… value" row used on review, receipt, and transfer-detail cards.
struct DetailRow: View {
    let label: String
    let value: String
    var monospaced = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                labelText
                Spacer(minLength: AppSpacing.sm)
                valueText.multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                labelText
                valueText
            }
        }
        .frame(minHeight: AppHitTarget.minimum)
        .accessibilityElement(children: .combine)
    }

    private var labelText: some View {
        Text(label)
            .font(AppTypography.supporting)
            .foregroundStyle(AppColors.textSecondary)
    }

    private var valueText: some View {
        Text(value)
            .font(monospaced ? AppTypography.body.weight(.semibold).monospaced() : AppTypography.body.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(AppColors.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A value with a copy button. Copy gives a haptic and a VoiceOver announcement.
struct CopyableValueRow: View {
    let label: String
    let value: String
    /// What to put on the pasteboard, when it differs from the display (e.g. without spaces).
    var copyValue: String?

    @State private var copies = 0

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(label)
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                Text(value)
                    .font(AppTypography.body.weight(.semibold).monospaced())
                    .foregroundStyle(AppColors.textPrimary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button(action: copy) {
                Image(systemName: copies > 0 ? "checkmark" : "doc.on.doc")
                    .font(.system(size: AppIconSize.md, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                    .background(AppColors.primarySoft, in: Circle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label) хуулах")
        }
        .sensoryFeedback(.success, trigger: copies)
    }

    private func copy() {
        UIPasteboard.general.string = copyValue ?? value
        copies += 1
        AccessibilityNotification.Announcement("\(label) хуулагдлаа").post()
    }
}

/// A radio-style selectable card (amount options, payment methods).
struct SelectableCard<Content: View>: View {
    let isSelected: Bool
    var isEnabled = true
    let accessibilityLabel: String
    let action: () -> Void
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: AppIconSize.lg))
                    .foregroundStyle(isSelected ? AppColors.primaryText : AppColors.textSecondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(AppSpacing.cardPadding)
            .frame(maxWidth: .infinity, minHeight: AppHitTarget.minimum, alignment: .leading)
            .background(isSelected ? AppColors.primarySoft : AppColors.surface,
                        in: AppRadius.shape(AppRadius.card))
            .overlay(AppRadius.shape(AppRadius.card)
                .strokeBorder(isSelected ? AppColors.primaryText : AppColors.hairline,
                              lineWidth: isSelected ? 1.5 : 1))
            .contentShape(AppRadius.shape(AppRadius.card))
            .animation(AppMotion.resolved(AppMotion.micro, reduceMotion: reduceMotion), value: isSelected)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.55)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

/// Section heading inside a flow screen.
struct FlowSectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(AppTypography.cardTitle)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.top, AppSpacing.xs)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Inline notice (info / warning / danger) with icon + text — never color alone.
struct InlineNotice: View {
    let tone: StatusTone
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .foregroundStyle(tone.colors.text)
                .accessibilityHidden(true)
            Text(text)
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.sm)
        .background(tone.colors.tint, in: AppRadius.shape(AppRadius.lg))
        .accessibilityElement(children: .combine)
    }
}
