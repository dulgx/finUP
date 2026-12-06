import SwiftUI

// Amount input. Spec: docs/design-system.md §6.2 (numeric keypad, live MoneyFormat, min/max helper), §3.1.

/// Pure parsing / grouping for typed amounts — unit-tested.
enum AmountInputFormatter {
    /// Up to 13 digits (≈ 9.9 trillion ₮) — more is never a valid loan input.
    static let maxDigits = 13

    /// Digits only → `Decimal`. Empty or digit-free input → `nil`. Ignores grouping and stray characters.
    static func parse(_ text: String) -> Decimal? {
        let digits = String(text.filter(\.isASCIIDigit).drop { $0 == "0" }.prefix(maxDigits))
        if digits.isEmpty { return text.contains("0") ? 0 : nil }
        return Decimal(string: digits)
    }

    /// "3,000,000" — the `MoneyFormat` number without the currency symbol (it is shown as a suffix).
    static func grouped(_ value: Decimal) -> String {
        let suffix = MoneyFormat.nonBreakingSpace + MoneyFormat.symbol
        let text = MoneyFormat.amount(value)
        return text.hasSuffix(suffix) ? String(text.dropLast(suffix.count)) : text
    }

    /// Re-formats what the user typed, keeping it parseable.
    static func reformat(_ text: String) -> String {
        parse(text).map(grouped) ?? ""
    }
}

/// Money input with numeric keypad, live grouping, and a `₮` suffix.
///
/// The binding updates on every keystroke. Use `onEditingEnded` to clamp / snap the value
/// (the calculator does so), so the field never fights the customer while they type.
struct AppAmountField: View {
    let label: String
    @Binding var value: Decimal?
    var placeholder = "0"
    var helper: String?
    var error: String?
    var isDisabled = false
    var onEditingEnded: (() -> Void)?

    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var state: InputFieldState {
        .resolve(isFocused: isFocused, hasError: error != nil, isDisabled: isDisabled)
    }

    var body: some View {
        InputFieldLayout(label: label, helper: helper, error: error) {
            HStack(spacing: AppSpacing.xs) {
                TextField(placeholder, text: $text)
                    .financialFont(AppTypography.metric)
                    .foregroundStyle(AppColors.textPrimary)
                    .keyboardType(.numberPad)
                    .focused($isFocused)
                    .disabled(isDisabled)
                    .accessibilityLabel(label)
                    .accessibilityValue(value.map { MoneyFormat.spoken($0) } ?? "Хоосон")
                    .accessibilityHint(error ?? helper ?? "")
                Text(MoneyFormat.symbol)
                    .font(AppTypography.metric)
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .inputChrome(state)
            .contentShape(Rectangle())
            .onTapGesture { if !isDisabled { isFocused = true } }
        }
        .onAppear { text = value.map(AmountInputFormatter.grouped) ?? "" }
        .onChange(of: text) { _, newText in
            let formatted = AmountInputFormatter.reformat(newText)
            if formatted != newText { text = formatted }
            let parsed = AmountInputFormatter.parse(newText)
            if parsed != value { value = parsed }
        }
        .onChange(of: value) { _, newValue in
            // External change (slider, snapping) → reflect it unless it's what the user is typing.
            if AmountInputFormatter.parse(text) != newValue {
                text = newValue.map(AmountInputFormatter.grouped) ?? ""
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { onEditingEnded?() }
        }
        .toolbar {
            if isFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Болсон") { isFocused = false }
                }
            }
        }
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}

#Preview("Amount field") {
    @Previewable @State var amount: Decimal? = 3_000_000
    @Previewable @State var empty: Decimal?
    VStack(spacing: AppSpacing.lg) {
        AppAmountField(label: "Зээлийн хэмжээ", value: $amount, helper: "500,000 ₮ – 10,000,000 ₮")
        AppAmountField(label: "Сарын орлого", value: $empty, error: "Сарын орлогоо оруулна уу.")
    }
    .padding()
    .background(AppColors.background)
}
