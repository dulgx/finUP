import SwiftUI

// System states. Spec: docs/design-system.md §6.8, docs/functional-requirements.md §7.22
// Loading · Empty · Error · Offline · Stale data

// MARK: - Empty (FR-191)

/// Explains why a list is empty and offers the next relevant action.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: AppIconSize.xl * 1.5, weight: .regular))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.cardTitle)
                .foregroundStyle(AppColors.textPrimary)
            Text(message)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
            if let actionTitle, let action {
                AppButton(title: actionTitle, variant: .secondary, fullWidth: false, action: action)
                    .padding(.top, AppSpacing.xs)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xl)
    }
}

// MARK: - Error (FR-192, FR-198)

/// Customer-language error with a safe recovery action and an optional support reference.
/// Never show stack traces or internal codes other than the reference.
struct ErrorStateView: View {
    var title = "Алдаа гарлаа"
    let message: String
    /// Support reference code, e.g. the request correlation ID (FR-198).
    var reference: String?
    var retryTitle = "Дахин оролдох"
    var isRetrying = false
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: AppIconSize.xl * 1.5))
                .foregroundStyle(AppColors.danger.text)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.cardTitle)
                .foregroundStyle(AppColors.textPrimary)
            Text(message)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
            if let reference {
                Text("Лавлах код: \(reference)")
                    .font(AppTypography.caption.monospaced())
                    .foregroundStyle(AppColors.textSecondary)
                    .textSelection(.enabled)
            }
            if let retry {
                AppButton(title: retryTitle, systemImage: "arrow.clockwise", variant: .secondary,
                          fullWidth: false, isLoading: isRetrying, action: retry)
                    .padding(.top, AppSpacing.xs)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xl)
    }
}

// MARK: - Offline (FR-193, FR-197)

/// Shown at the top of a screen when the connection is lost.
struct OfflineBanner: View {
    /// When the visible data was last refreshed, if known.
    var lastUpdated: Date?

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: "wifi.slash")
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("Интернэт холболт алга")
                    .font(AppTypography.supporting.weight(.semibold))
                Text(detail)
                    .font(AppTypography.footnote)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(AppColors.warning.text)
        .padding(AppSpacing.md)
        .background(AppColors.warning.tint, in: AppRadius.shape(AppRadius.lg))
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if let lastUpdated {
            "Төлбөр болон хүсэлт илгээх боломжгүй. Сүүлд шинэчилсэн: \(AsOfLabel.format(lastUpdated))"
        } else {
            "Төлбөр болон хүсэлт илгээх боломжгүй."
        }
    }
}

// MARK: - Stale data (BR-012, FR-129, FR-195)

/// "Шинэчилсэн: 16:24" — freshness indicator for balances and payment status.
struct AsOfLabel: View {
    let date: Date
    @Environment(\.onBrandSurface) private var onBrand

    var body: some View {
        Label("Шинэчилсэн: \(Self.format(date))", systemImage: "clock.arrow.circlepath")
            .font(AppTypography.caption)
            .foregroundStyle(AppColors.secondaryText(onBrand: onBrand))
            .monospacedDigit()
    }

    /// "09:05" for today, "12-р сарын 5, 09:05" otherwise.
    /// Built from calendar components instead of a locale format: `mn_MN` renders months
    /// as Roman numerals ("XII/05"), which customers don't use.
    nonisolated static func format(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        guard !calendar.isDate(date, inSameDayAs: now) else { return time }
        return "\(c.month ?? 0)-р сарын \(c.day ?? 0), \(time)"
    }
}

// MARK: - Loading skeleton (FR-190)

private struct SkeletonModifier: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    func body(content: Content) -> some View {
        if isActive {
            content
                .redacted(reason: .placeholder)
                .opacity(pulse ? 0.45 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(), value: pulse)
                .onAppear { pulse = true }
                .accessibilityLabel("Уншиж байна")
                .allowsHitTesting(false)
        } else {
            content
        }
    }
}

extension View {
    /// Redacted placeholder with a gentle pulse (static when Reduce Motion is on).
    func skeleton(_ isActive: Bool) -> some View {
        modifier(SkeletonModifier(isActive: isActive))
    }
}
