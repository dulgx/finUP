import SwiftUI

// Inputs. Spec: docs/design-system.md §6.2
// States: default (surface + 1 pt hairline) · focused (primaryFill border + 3 pt ring at 20%)
//         · filled · error (danger.text border + icon + message below) · disabled.

enum InputFieldState: Sendable, CaseIterable {
    case normal, focused, error, disabled

    static func resolve(isFocused: Bool, hasError: Bool, isDisabled: Bool) -> InputFieldState {
        if isDisabled { return .disabled }
        if hasError { return .error }
        return isFocused ? .focused : .normal
    }
}

/// Minimum control height — above the 44 pt hit target, matches buttons' visual weight.
enum AppInputMetrics {
    static let height: CGFloat = 52
    static let focusRing: CGFloat = 3
}

private struct InputChrome: ViewModifier {
    let state: InputFieldState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shape = AppRadius.shape(AppRadius.control)
        content
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: AppInputMetrics.height)
            .background(state == .disabled ? AppColors.neutral.tint : AppColors.surface, in: shape)
            .overlay(shape.strokeBorder(borderColor, lineWidth: state == .normal || state == .disabled ? 1 : 1.5))
            .overlay {
                if state == .focused {
                    shape.inset(by: -AppInputMetrics.focusRing / 2)
                        .stroke(AppColors.primaryFill.opacity(0.2), lineWidth: AppInputMetrics.focusRing)
                        .allowsHitTesting(false)
                }
            }
            .animation(reduceMotion ? nil : AppMotion.micro, value: state)
    }

    private var borderColor: Color {
        switch state {
        case .normal, .disabled: AppColors.hairline
        case .focused:           AppColors.primaryFill
        case .error:             AppColors.danger.text
        }
    }
}

extension View {
    /// Field surface, border, and focus ring for a given input state (§6.2).
    func inputChrome(_ state: InputFieldState) -> some View {
        modifier(InputChrome(state: state))
    }
}

/// Label above, field in the middle, helper or error below. Shared by every input.
struct InputFieldLayout<Field: View>: View {
    let label: String
    var helper: String?
    var error: String?
    var isOptional = false
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(spacing: AppSpacing.xxs) {
                Text(label)
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                if isOptional {
                    Text("(сонголттой)")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
            .accessibilityHidden(true) // the field itself carries the label

            field

            InputMessage(helper: helper, error: error)
        }
    }
}

/// Helper text, or an error with icon when present. Error is never color alone (§6.6).
struct InputMessage: View {
    var helper: String?
    var error: String?

    var body: some View {
        if let error {
            Label {
                Text(error)
            } icon: {
                Image(systemName: "exclamationmark.circle.fill")
            }
            .font(AppTypography.footnote)
            .foregroundStyle(AppColors.danger.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true) // announced through the field's hint
        } else if let helper {
            Text(helper)
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }
}

/// Text input with label, helper, error, and disabled states.
///
/// ```swift
/// AppTextField(label: "Регистрийн дугаар", text: $register,
///              helper: "2 үсэг, 8 оронтой тоо", error: errors[.registerNumber])
/// ```
struct AppTextField: View {
    let label: String
    @Binding var text: String
    var placeholder = ""
    var helper: String?
    var error: String?
    var isDisabled = false
    var isOptional = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var autocapitalization: TextInputAutocapitalization = .sentences
    /// Shown inside the field on the trailing side, e.g. `checkmark.seal.fill` for verified data.
    var trailingSystemImage: String?
    var onSubmit: (() -> Void)?

    @FocusState private var isFocused: Bool

    private var state: InputFieldState {
        .resolve(isFocused: isFocused, hasError: error != nil, isDisabled: isDisabled)
    }

    var body: some View {
        InputFieldLayout(label: label, helper: helper, error: error, isOptional: isOptional) {
            HStack(spacing: AppSpacing.xs) {
                TextField(placeholder, text: $text)
                    .font(AppTypography.body)
                    .foregroundStyle(isDisabled ? AppColors.textSecondary : AppColors.textPrimary)
                    .keyboardType(keyboard)
                    .textContentType(contentType)
                    .textInputAutocapitalization(autocapitalization)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .disabled(isDisabled)
                    .submitLabel(.next)
                    .onSubmit { onSubmit?() }
                    .accessibilityLabel(label)
                    .accessibilityHint(error ?? helper ?? "")
                if let trailingSystemImage {
                    Image(systemName: trailingSystemImage)
                        .foregroundStyle(AppColors.primaryText)
                        .accessibilityHidden(true)
                }
                if error != nil {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(AppColors.danger.text)
                        .accessibilityHidden(true)
                }
            }
            .inputChrome(state)
            .contentShape(Rectangle())
            .onTapGesture { if !isDisabled { isFocused = true } }
        }
    }
}

#Preview("Text field states") {
    @Previewable @State var empty = ""
    @Previewable @State var filled = "УБ90010112"
    ScrollView {
        VStack(spacing: AppSpacing.lg) {
            AppTextField(label: "Нэр", text: $empty, placeholder: "Бат", helper: "Иргэний үнэмлэх дээрхтэй адил")
            AppTextField(label: "Регистрийн дугаар", text: $filled, trailingSystemImage: "checkmark.seal.fill")
            AppTextField(label: "Регистрийн дугаар", text: $empty,
                         error: "2 үсэг, 8 оронтой тоо байна. Жишээ нь: УБ90010112")
            AppTextField(label: "Утас", text: .constant("99112233"), helper: "Бүртгэлтэй дугаар", isDisabled: true)
        }
        .padding()
    }
    .background(AppColors.background)
}
