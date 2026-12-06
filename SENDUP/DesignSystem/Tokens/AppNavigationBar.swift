import UIKit

/// Editorial navigation titles (Art Direction v1.0: bold italic headings).
///
/// SwiftUI's `.navigationTitle` has no font modifier, so every screen title would otherwise be the
/// stock upright system bold. Setting the UIKit appearance once makes all ~30 titles — large and
/// inline — heavy italic navy, matching `AppTypography.heroTitle` and the wordmark.
enum AppNavigationBar {
    @MainActor
    static func applyEditorialTitles() {
        let appearance = UINavigationBar.appearance()
        let color = UIColor(resource: .textPrimary)
        appearance.largeTitleTextAttributes = [
            .font: heavyItalic(size: 34, style: .largeTitle),
            .foregroundColor: color,
        ]
        appearance.titleTextAttributes = [
            .font: heavyItalic(size: 17, style: .headline),
            .foregroundColor: color,
        ]
    }

    /// SF Pro Heavy Italic, scaled with Dynamic Type for the given text style.
    static func heavyItalic(size: CGFloat, style: UIFont.TextStyle) -> UIFont {
        // `withSymbolicTraits` rebuilds the trait dictionary and silently drops the weight,
        // so weight and italic are set together in one traits attribute.
        let descriptor = UIFont.systemFont(ofSize: size).fontDescriptor.addingAttributes([
            .traits: [
                UIFontDescriptor.TraitKey.weight: UIFont.Weight.heavy.rawValue,
                UIFontDescriptor.TraitKey.symbolic: UIFontDescriptor.SymbolicTraits.traitItalic.rawValue,
            ],
        ])
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }
}
