import SwiftUI

/// Corner radii — names match the Figma variables (`radius-sm` … `radius-2xl`).
/// Always use `.continuous` corners. Pills and avatars use `Capsule()` / `Circle()`.
/// Spec: docs/design-system.md §4.2
enum AppRadius {
    // MARK: Scale (Figma names)
    static let sm:  CGFloat = 8    // radius-sm  — small elements, chips
    static let md:  CGFloat = 12   // radius-md  — inputs, buttons
    static let lg:  CGFloat = 16   // radius-lg  — small cards, tiles
    static let xl:  CGFloat = 20   // radius-xl  — cards
    static let xxl: CGFloat = 24   // radius-2xl — modals, hero cards

    // MARK: Semantic
    static let control = md      // inputs
    static let button  = lg      // Art Direction: buttons 14–16
    static let card    = xl
    static let feature = xxl
    static let sheet   = xxl

    static func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
