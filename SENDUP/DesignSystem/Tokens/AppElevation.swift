import SwiftUI

/// Shadows — values match the Figma tokens (`shadow-sm/md/lg`, navy-950 based).
/// Dark mode never uses shadows; depth comes from `surfaceElevated`.
/// Spec: docs/design-system.md §4.3
enum AppElevation {
    case flat
    case sm      // 0 1 2  @ 5%  — cards on background
    case md      // 0 4 12 @ 6%  — hero card, floating tiles
    case lg      // 0 12 32 @ 10% — custom popovers / overlays

    fileprivate var shadow: (opacity: Double, radius: CGFloat, y: CGFloat)? {
        switch self {
        case .flat: nil
        // CSS blur ≈ 2 × SwiftUI radius
        case .sm: (0.05, 1, 1)
        case .md: (0.06, 6, 4)
        case .lg: (0.10, 16, 12)
        }
    }
}

private struct ElevationModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let level: AppElevation

    func body(content: Content) -> some View {
        if colorScheme == .light, let s = level.shadow {
            content.shadow(color: Color(.textPrimary).opacity(s.opacity), radius: s.radius, x: 0, y: s.y)
        } else {
            content
        }
    }
}

extension View {
    func elevation(_ level: AppElevation) -> some View {
        modifier(ElevationModifier(level: level))
    }
}
