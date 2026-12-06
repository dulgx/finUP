import SwiftUI

/// Surface elevation. Depth comes from surface color, not heavy shadows.
/// Dark mode never uses shadows. Spec: docs/design-system.md §4.3
enum AppElevation {
    case flat
    case raised
}

private struct ElevationModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let level: AppElevation

    func body(content: Content) -> some View {
        if level == .raised && colorScheme == .light {
            content.shadow(color: Color(.textPrimary).opacity(0.06), radius: 4, x: 0, y: 2)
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
