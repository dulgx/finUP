import SwiftUI

/// Corner radii. Always use `.continuous` corners. Pills use `Capsule()`.
/// Spec: docs/design-system.md §4.2
enum AppRadius {
    static let sm:      CGFloat = 10
    static let control: CGFloat = 14
    static let card:    CGFloat = 20
    static let feature: CGFloat = 26
    static let sheet:   CGFloat = 30

    static func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
