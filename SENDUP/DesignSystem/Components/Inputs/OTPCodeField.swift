import SwiftUI

// Shared by contract signing (FR-103) and sign-in (FR-012).

/// Six-cell one-time-code input. A single real `TextField` (numeric keypad,
/// `.oneTimeCode` autofill, paste) sits on top of the cells with clear text, so VoiceOver
/// and the keyboard interact with a normal field while the cells show the digits.
struct OTPCodeField: View {
    @Binding var code: String
    let length: Int
    var hasError = false
    var isDisabled = false

    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            cells
            TextField("", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .focused($focused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .disabled(isDisabled)
                .accessibilityLabel("Баталгаажуулах код")
                .accessibilityValue(code.isEmpty ? "Хоосон" : "\(code.count) / \(length) орон: \(code.map(String.init).joined(separator: " "))")
                .accessibilityHint(hasError ? "Код буруу байна, дахин оруулна уу" : "\(length) оронтой код")
        }
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { focused = true }
        .onChange(of: isDisabled) { _, disabled in if !disabled { focused = true } }
    }

    private var cells: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach(0..<length, id: \.self) { index in
                let digit = index < code.count ? String(code[code.index(code.startIndex, offsetBy: index)]) : ""
                let isCurrent = focused && index == min(code.count, length - 1)
                Text(digit)
                    .font(AppTypography.pageTitle)
                    .monospacedDigit()
                    .foregroundStyle(AppColors.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(AppColors.surface, in: AppRadius.shape(AppRadius.control))
                    .overlay {
                        AppRadius.shape(AppRadius.control)
                            .strokeBorder(borderColor(isCurrent: isCurrent), lineWidth: isCurrent || hasError ? 2 : 1)
                    }
                    .animation(reduceMotion ? nil : AppMotion.micro, value: isCurrent)
            }
        }
        .opacity(isDisabled ? 0.6 : 1)
        .accessibilityHidden(true)
    }

    private func borderColor(isCurrent: Bool) -> Color {
        if hasError { return AppColors.danger.text }
        return isCurrent ? AppColors.primaryFill : AppColors.hairline
    }
}
