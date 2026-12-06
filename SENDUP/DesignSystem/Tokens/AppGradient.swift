import SwiftUI

/// Brand gradient: mint → green, 110°.
/// Use only for brand highlights, promotional banners, and selected states —
/// never on every button or card, and never behind body text other than navy.
/// Spec: docs/design-system.md §2.5
enum AppGradient {
    /// CSS `linear-gradient(110deg, #A8F5D1, #00E878)`.
    /// 110° points right and slightly down: start ≈ (0, 0.32), end ≈ (1, 0.68).
    static let brand = LinearGradient(
        colors: [AppColors.mint, AppColors.primaryFill],
        startPoint: UnitPoint(x: 0, y: 0.32),
        endPoint: UnitPoint(x: 1, y: 0.68)
    )
}
