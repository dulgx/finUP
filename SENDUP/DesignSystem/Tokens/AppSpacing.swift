import CoreGraphics

/// 4-pt base, 8-pt rhythm. Figma `space-1 … space-16` map to xxs … giant.
/// Spec: docs/design-system.md §4.1
enum AppSpacing {
    static let xxs:  CGFloat = 4
    static let xs:   CGFloat = 8
    static let sm:   CGFloat = 12
    static let md:   CGFloat = 16
    static let lg:   CGFloat = 20
    static let xl:   CGFloat = 24
    static let xxl:  CGFloat = 32
    static let xxxl: CGFloat = 40
    static let huge: CGFloat = 48
    static let giant: CGFloat = 64

    // MARK: Semantic layout
    static let screenMargin    = md
    static let cardGap         = sm
    static let cardPadding     = md
    static let featuredPadding = lg
    static let sectionGap      = xl
}

/// Icon sizes and hit targets. Spec: docs/design-system.md §4.4
enum AppIconSize {
    static let sm: CGFloat = 16
    static let md: CGFloat = 20
    static let lg: CGFloat = 24
    static let xl: CGFloat = 28
}

enum AppHitTarget {
    static let minimum: CGFloat = 44
}
