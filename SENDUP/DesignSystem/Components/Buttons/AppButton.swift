import SwiftUI

// Buttons. Spec: docs/design-system.md §6.1
// States: default · pressed · disabled · loading (FR §14.4)

enum AppButtonVariant: Sendable, CaseIterable {
    /// Green fill, navy text. One per screen section.
    case primary
    /// Surface + hairline border, navy text.
    case secondary
    /// Text only, `primaryText`.
    case tertiary
    /// Danger fill, white text. Always followed by a confirmation.
    case destructive

    var foreground: Color {
        switch self {
        case .primary:     AppColors.textOnPrimary
        case .secondary:   AppColors.textPrimary
        case .tertiary:    AppColors.primaryText
        case .destructive: AppColors.textOnFill
        }
    }

    func background(pressed: Bool) -> Color {
        switch self {
        case .primary:     pressed ? AppColors.primaryFillPressed : AppColors.primaryFill
        case .secondary:   pressed ? AppColors.surfaceElevated : AppColors.surface
        case .tertiary:    pressed ? AppColors.primarySoft : .clear
        case .destructive: AppColors.danger.fill
        }
    }

    /// Art Direction: 52–56 pt.
    var height: CGFloat { self == .tertiary ? AppHitTarget.minimum : 54 }
}

struct AppButtonStyle: ButtonStyle {
    var variant: AppButtonVariant = .primary
    var fullWidth = true

    func makeBody(configuration: Configuration) -> some View {
        AppButtonBody(configuration: configuration, variant: variant, fullWidth: fullWidth)
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    static func app(_ variant: AppButtonVariant, fullWidth: Bool = true) -> AppButtonStyle {
        AppButtonStyle(variant: variant, fullWidth: fullWidth)
    }
}

private struct AppButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let variant: AppButtonVariant
    let fullWidth: Bool

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(.body, weight: .semibold))
            .foregroundStyle(variant.foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, AppSpacing.md)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: variant.height)
            .background(variant.background(pressed: pressed), in: AppRadius.shape(AppRadius.button))
            .overlay {
                if variant == .secondary {
                    AppRadius.shape(AppRadius.button).strokeBorder(AppColors.hairline, lineWidth: 1)
                }
            }
            .contentShape(AppRadius.shape(AppRadius.button))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .animation(AppMotion.press, value: pressed)
    }
}

/// Standard button with a loading state.
///
/// While `isLoading` is true the label is replaced by a spinner **without changing width**,
/// and taps are ignored — the first line of defense against duplicate submissions
/// (FR-064, FR-142). The backend idempotency key is still required.
struct AppButton: View {
    let title: String
    var systemImage: String?
    var variant: AppButtonVariant = .primary
    var fullWidth = true
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                label.opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView().tint(variant.foreground)
                }
            }
        }
        .buttonStyle(.app(variant, fullWidth: fullWidth))
        .allowsHitTesting(!isLoading)
        .accessibilityLabel(title)
        .accessibilityValue(isLoading ? "Уншиж байна" : "")
    }

    @ViewBuilder private var label: some View {
        if let systemImage {
            Label(title, systemImage: systemImage)
        } else {
            Text(title)
        }
    }
}

/// 44 × 44 pt circular icon button. `accessibilityLabel` is required because there is no visible text.
struct AppIconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .background(AppColors.primarySoft, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}
