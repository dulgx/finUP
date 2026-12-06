import SwiftUI

/// Motion tokens. Spec: docs/design-system.md §10
enum AppMotion {
    /// 150–200 ms — button press, small state changes.
    static let micro    = Animation.easeOut(duration: 0.18)
    /// 250–350 ms — screen-level and card transitions.
    static let standard = Animation.spring(duration: 0.30, bounce: 0.12)
    /// Success moments.
    static let emphasis = Animation.spring(duration: 0.35, bounce: 0.18)

    /// Returns a cross-fade when Reduce Motion is on.
    static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : animation
    }
}
