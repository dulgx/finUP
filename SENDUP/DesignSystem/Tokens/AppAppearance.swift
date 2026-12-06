import SwiftUI

/// The customer's light/dark choice (Profile → Тохиргоо). `.system` follows iOS and is the default,
/// so nothing changes for anyone who never opens the setting.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Систем"
        case .light:  "Цайвар"
        case .dark:   "Бараан"
        }
    }

    /// `nil` hands the decision back to iOS.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light:  .light
        case .dark:   .dark
        }
    }
}
