import SwiftUI

// Bento Grid primitives. Spec: docs/design-system.md §4.5–4.6
//
// A dashboard has < 10 cards, so there is no lazy grid: a VStack of full-width cards
// plus `BentoRow` pairs. `LazyVGrid` cannot span columns (`gridCellColumns` is Grid-only).

/// Two cards side by side with equal width and equal height.
/// Collapses to a vertical stack at accessibility text sizes (AX1–AX5).
struct BentoRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.cardGap))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppSpacing.cardGap))

        layout { content }
            // Children use maxHeight: .infinity; fixedSize lets them share the tallest height.
            .fixedSize(horizontal: false, vertical: true)
    }
}

enum CardEmphasis: Sendable {
    /// 16 pt padding, `radius-xl`, hairline border, no shadow.
    case standard
    /// 20 pt padding, `radius-2xl`, hairline border + `shadow-sm` — one per screen section.
    case featured
}

private struct BentoCardStyle: ViewModifier {
    let emphasis: CardEmphasis
    let background: Color

    func body(content: Content) -> some View {
        let featured = emphasis == .featured
        let shape = AppRadius.shape(featured ? AppRadius.feature : AppRadius.card)
        content
            .padding(featured ? AppSpacing.featuredPadding : AppSpacing.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(background, in: shape)
            // Art Direction: subtle border, shadows only where they add hierarchy.
            .overlay(shape.strokeBorder(AppColors.hairline, lineWidth: 1))
            .elevation(featured ? .sm : .flat)
    }
}

extension View {
    /// Wraps content in a bento card surface.
    /// - Parameter background: Defaults to `surface`. Use a status `tint` for notice cards.
    func bentoCard(_ emphasis: CardEmphasis = .standard,
                   background: Color = AppColors.surface) -> some View {
        modifier(BentoCardStyle(emphasis: emphasis, background: background))
    }
}

/// Small uppercase card header used at the top of bento cards ("ДАРААГИЙН ТӨЛӨЛТ").
struct BentoCardHeader: View {
    let title: String
    var systemImage: String?
    @Environment(\.onBrandSurface) private var onBrand

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(AppTypography.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            } else {
                // Editorial kicker rule — the same mark as `Kicker`.
                Capsule().fill(onBrand ? AppColors.textOnPrimary : AppColors.primaryFill)
                    .frame(width: 14, height: 3).accessibilityHidden(true)
            }
            Text(title.uppercased())
                .font(AppTypography.caption.weight(.bold))
                .tracking(1.2)
        }
        .foregroundStyle(AppColors.secondaryText(onBrand: onBrand))
        .accessibilityAddTraits(.isHeader)
    }
}
