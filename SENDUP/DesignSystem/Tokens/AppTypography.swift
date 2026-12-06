import SwiftUI

/// Type scale bound to Dynamic Type text styles. Spec: docs/design-system.md §3
enum AppTypography {
    /// 34 pt · Heavy · Italic — hero amounts. Echoes the bold italic wordmark (Art Direction v1.0 §2).
    static let display      = Font.system(.largeTitle, weight: .heavy).italic()
    /// 34 pt · Heavy · Italic — screen hero titles ("Сайн байна уу, Бат").
    static let heroTitle    = Font.system(.largeTitle, weight: .heavy).italic()
    /// 28 pt · Bold
    static let pageTitle    = Font.system(.title, weight: .bold)
    /// 22 pt · Bold · Italic — section headings ("Идэвхтэй", month groups). Editorial voice below the hero.
    static let sectionTitle = Font.system(.title2, weight: .bold).italic()
    /// 17 pt · Semibold
    static let cardTitle    = Font.system(.headline)
    /// 20 pt · Bold · Italic — amount or key figure inside a metric card (amounts are always bold italic).
    static let metric       = Font.system(.title3, weight: .bold).italic()
    /// 16 pt · Regular
    static let body         = Font.system(.callout)
    /// 15 pt · Regular
    static let supporting   = Font.system(.subheadline)
    /// 13 pt · Regular — disclosures, helper text.
    static let footnote     = Font.system(.footnote)
    /// 12 pt · Regular — metadata, timestamps.
    static let caption      = Font.system(.caption)
}

extension View {
    /// Applies a financial font with tabular digits so amounts don't jitter when they update.
    func financialFont(_ font: Font) -> some View {
        self.font(font).monospacedDigit()
    }
}
