import SwiftUI

// Amount display. Spec: docs/design-system.md §6.4 (provenance), §6.5 (discreet mode), §3.1 (format)

/// Where an amount comes from. The three kinds must never look the same.
enum AmountProvenance: Sendable, CaseIterable {
    /// Client-side calculator output. Shown with "≈" and secondary color.
    case estimated
    /// Server pre-assessment, not approved (FR-044, BR-002).
    case indicative
    /// Server-approved offer or contract value.
    case confirmed

    var badge: BadgeStatus {
        switch self {
        case .estimated:  .init(label: "Тооцоолсон дүн", systemImage: "function", tone: .info)
        case .indicative: .init(label: "Урьдчилсан дүн", systemImage: "sparkles", tone: .info)
        case .confirmed:  .init(label: "Баталгаажсан", systemImage: "checkmark.seal.fill", tone: .success)
        }
    }
}

enum AppStorageKey {
    /// Discreet mode (§6.5). Shared by `AmountView` and `DiscreetModeToggle`.
    static let hideBalances = "hideBalances"
}

extension MoneyFormat {
    /// Amount text for use inside a sentence (where `AmountView` cannot be used).
    /// Every customer-specific amount must go through this so discreet mode covers it.
    static func amount(_ value: Decimal, hidden: Bool) -> String {
        hidden ? masked : amount(value)
    }

    /// VoiceOver counterpart of `amount(_:hidden:)` — a hidden amount is never spoken.
    static func spoken(_ value: Decimal, hidden: Bool) -> String {
        hidden ? AmountDisplay.spokenMasked : spoken(value)
    }
}

/// Pure display logic for an amount — kept separate from the view so it is unit-testable.
struct AmountDisplay: Equatable, Sendable {
    let text: String
    let spokenText: String
    let isSecondary: Bool

    static let estimatePrefix = "≈\u{00A0}"
    static let spokenMasked = "Дүн нуугдсан"

    init(value: Decimal, provenance: AmountProvenance?, signed: Bool, masked: Bool) {
        if masked {
            text = MoneyFormat.masked
            spokenText = Self.spokenMasked
            isSecondary = false
            return
        }
        let formatted = signed ? MoneyFormat.signed(value) : MoneyFormat.amount(value)
        let isEstimate = provenance == .estimated
        text = (isEstimate ? Self.estimatePrefix : "") + formatted
        spokenText = (isEstimate ? "Ойролцоогоор " : "") + MoneyFormat.spoken(value)
        isSecondary = isEstimate
    }
}

/// Renders a `Decimal` amount with the app money format, provenance, and discreet mode.
///
/// - Masked when discreet mode is on and `maskable` is true. Long-press reveals for 3 seconds.
/// - Status labels near an amount are never hidden by discreet mode — only the number is.
struct AmountView: View {
    let value: Decimal
    var provenance: AmountProvenance?
    var font: Font = AppTypography.metric
    var signed = false
    var maskable = true

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false
    @Environment(\.onBrandSurface) private var onBrand
    @State private var revealed = false
    @State private var revealTask: Task<Void, Never>?

    private var display: AmountDisplay {
        AmountDisplay(value: value, provenance: provenance, signed: signed,
                      masked: maskable && hideBalances && !revealed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(display.text)
                .financialFont(font)
                .foregroundStyle(display.isSecondary ? AppColors.secondaryText(onBrand: onBrand)
                                                     : AppColors.text(onBrand: onBrand))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(AppMotion.countUp, value: display)
                .onLongPressGesture(minimumDuration: 0.4) { revealTemporarily() }
                .accessibilityLabel(display.spokenText)
                .accessibilityHint(maskable && hideBalances && !revealed ? "Харахын тулд удаан дарна уу" : "")

            if let provenance {
                StatusBadge(status: provenance.badge)
            }
        }
        .onDisappear { revealTask?.cancel() }
    }

    private func revealTemporarily() {
        guard maskable, hideBalances else { return }
        revealed = true
        revealTask?.cancel()
        revealTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            revealed = false
        }
    }
}

/// Toolbar eye toggle for discreet mode.
struct DiscreetModeToggle: View {
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        Button {
            hideBalances.toggle()
        } label: {
            Image(systemName: hideBalances ? "eye.slash" : "eye")
        }
        .accessibilityLabel(hideBalances ? "Дүнг харуулах" : "Дүнг нуух")
        .sensoryFeedback(.selection, trigger: hideBalances)
    }
}
