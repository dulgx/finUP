import SwiftUI

// Checkbox, radio group, stepper. Spec: docs/design-system.md §6.2
// All rows are at least 44 pt tall; state is conveyed by icon + VoiceOver trait/value, not color alone.

// MARK: - Checkbox

/// Square checkbox for `Toggle`. Never preselect a required consent (FR-034).
///
/// ```swift
/// Toggle(isOn: $accepted) { Text("Зөвшөөрч байна") }
///     .toggleStyle(.appCheckbox(hasError: missing))
/// ```
struct AppCheckboxToggleStyle: ToggleStyle {
    var hasError = false

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: AppIconSize.lg, weight: .medium))
                    .foregroundStyle(iconColor(isOn: configuration.isOn))
                    .accessibilityHidden(true)
                configuration.label
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: AppHitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "Сонгосон" : "Сонгоогүй")
        .sensoryFeedback(.selection, trigger: configuration.isOn)
    }

    private func iconColor(isOn: Bool) -> Color {
        if isOn { return AppColors.primaryText }
        return hasError ? AppColors.danger.text : AppColors.textSecondary
    }
}

extension ToggleStyle where Self == AppCheckboxToggleStyle {
    static var appCheckbox: AppCheckboxToggleStyle { AppCheckboxToggleStyle() }
    static func appCheckbox(hasError: Bool) -> AppCheckboxToggleStyle { AppCheckboxToggleStyle(hasError: hasError) }
}

// MARK: - Radio group

/// Single choice from a short list. Each option is a full-width 44 pt+ row.
struct AppRadioGroup<Option: Hashable & Identifiable>: View {
    let label: String
    let options: [Option]
    @Binding var selection: Option?
    let title: (Option) -> String
    var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(label)
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(options) { option in
                    row(option)
                    if option.id != options.last?.id {
                        Divider().overlay(AppColors.hairline).padding(.leading, AppSpacing.md)
                    }
                }
            }
            .background(AppColors.surface, in: AppRadius.shape(AppRadius.control))
            .overlay(AppRadius.shape(AppRadius.control)
                .strokeBorder(error == nil ? AppColors.hairline : AppColors.danger.text, lineWidth: 1))
            InputMessage(error: error)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func row(_ option: Option) -> some View {
        let isSelected = option == selection
        return Button {
            selection = option
        } label: {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: AppIconSize.lg))
                    .foregroundStyle(isSelected ? AppColors.primaryText : AppColors.textSecondary)
                    .accessibilityHidden(true)
                Text(title(option))
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: AppHitTarget.minimum + AppSpacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(error ?? "")
    }
}

// MARK: - Stepper

/// − value + control with 44 pt buttons. VoiceOver: adjustable (swipe up / down).
struct AppStepper: View {
    let label: String
    /// Displayed and spoken value, e.g. "12 сар".
    let valueText: String
    let canDecrement: Bool
    let canIncrement: Bool
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            AppIconButton(systemImage: "minus", accessibilityLabel: "Багасгах", action: onDecrement)
                .disabled(!canDecrement)
                .opacity(canDecrement ? 1 : 0.4)
            Text(valueText)
                .financialFont(AppTypography.metric)
                .foregroundStyle(AppColors.textPrimary)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText())
            AppIconButton(systemImage: "plus", accessibilityLabel: "Нэмэх", action: onIncrement)
                .disabled(!canIncrement)
                .opacity(canIncrement ? 1 : 0.4)
        }
        .padding(.horizontal, AppSpacing.xs)
        .frame(minHeight: AppInputMetrics.height)
        .background(AppColors.surface, in: AppRadius.shape(AppRadius.control))
        .overlay(AppRadius.shape(AppRadius.control).strokeBorder(AppColors.hairline, lineWidth: 1))
        .sensoryFeedback(.selection, trigger: valueText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canIncrement { onIncrement() }
            case .decrement: if canDecrement { onDecrement() }
            @unknown default: break
            }
        }
    }
}

#Preview("Selection controls") {
    @Previewable @State var accepted = false
    @Previewable @State var term = 12
    @Previewable @State var source: IncomeSource?
    ScrollView {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            Toggle(isOn: $accepted) { Text("Зөвшөөрч байна") }.toggleStyle(.appCheckbox)
            Toggle(isOn: .constant(false)) { Text("Шаардлагатай") }.toggleStyle(.appCheckbox(hasError: true))
            AppStepper(label: "Хугацаа", valueText: "\(term) сар", canDecrement: term > 3, canIncrement: term < 24,
                       onDecrement: { term -= 3 }, onIncrement: { term += 3 })
            AppRadioGroup(label: "Орлогын эх үүсвэр", options: IncomeSource.allCases,
                          selection: $source, title: \.title)
        }
        .padding()
    }
    .background(AppColors.background)
}
