import SwiftUI

// Editorial primitives — the "Bold Editorial" half of Art Direction v1.0.
// Spec: docs/design-system.md §6.14
//
// The signature moves, used sparingly so they stay loud:
//   • one brand masthead per screen (mint→green gradient with grain, navy oversized heavy-italic
//     figure, "UP" watermark)
//   • numbered section headings ("01  Төлөлт") instead of boxed titles
//   • kickers: a short green rule + tracked uppercase label
//   • figures set large and tight; supporting copy small and quiet

// MARK: - Brand surface environment

extension EnvironmentValues {
    /// True inside `mastheadCard()`. Green is a fill-only color: shared components (amounts,
    /// kickers, "as of" labels, status lines) switch to navy text on it in light AND dark mode.
    @Entry var onBrandSurface = false
}

extension AppColors {
    /// Primary / secondary text for a component, depending on whether it sits on brand green.
    static func text(onBrand: Bool) -> Color { onBrand ? textOnPrimary : textPrimary }
    static func secondaryText(onBrand: Bool) -> Color { onBrand ? textOnPrimaryMuted : textSecondary }
}

// MARK: - Kicker

/// "▬ ЗЭЭЛИЙН ҮЛДЭГДЭЛ" — short brand rule + tracked uppercase label.
struct Kicker: View {
    let text: String
    @Environment(\.onBrandSurface) private var onBrand

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Capsule()
                // Green rule on neutral surfaces; navy rule on green.
                .fill(onBrand ? AppColors.textOnPrimary : AppColors.primaryFill)
                .frame(width: 14, height: 3)
                .accessibilityHidden(true)
            Text(text.uppercased())
                .font(AppTypography.caption.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(AppColors.secondaryText(onBrand: onBrand))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Section heading

/// "01  Сүүлийн гүйлгээ ············ Бүгд →" — magazine-style section opener on the page background.
struct EditorialSectionHeader: View {
    let index: Int
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
            Text(String(format: "%02d", index))
                .font(AppTypography.footnote.weight(.heavy).monospacedDigit())
                .foregroundStyle(AppColors.primaryText)
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: AppSpacing.sm)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: AppSpacing.xxs) {
                        Text(actionTitle)
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                    }
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(minHeight: AppHitTarget.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, AppSpacing.md)
        .overlay(alignment: .top) {
            // Hairline rule above each section, like a column break.
            Rectangle().fill(AppColors.hairline).frame(height: 1)
        }
    }
}

// MARK: - Brand masthead surface

private struct BrandMasthead: ViewModifier {
    func body(content: Content) -> some View {
        let shape = AppRadius.shape(AppRadius.feature)
        content
            .padding(AppSpacing.featuredPadding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                ZStack {
                    // Brand gradient, extended with the pressed green for depth at the far corner.
                    LinearGradient(colors: [AppColors.mint, AppColors.primaryFill, AppColors.primaryFillPressed],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    // Soft light from the top-left, like printed stock catching light.
                    RadialGradient(colors: [Color.white.opacity(0.35), .clear],
                                   center: .topLeading, startRadius: 0, endRadius: 240)
                    GrainNoise()
                    BrandWatermark()
                }
                .clipShape(shape)
            }
            .overlay(shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            // Green glow instead of a grey drop shadow.
            .shadow(color: AppColors.primaryFill.opacity(0.35), radius: 18, x: 0, y: 10)
            .environment(\.onBrandSurface, true)
    }
}

extension View {
    /// The brand masthead. One per screen — it is the loudest thing on the page.
    /// Content is navy (`onBrandSurface`), never white: white on brand green is 1.6:1.
    func mastheadCard() -> some View { modifier(BrandMasthead()) }
}

/// Film-grain texture: deterministic specks (fixed seed, so it never shimmers on redraw).
struct GrainNoise: View {
    var body: some View {
        Canvas { context, size in
            var rng = SeededGenerator(seed: 0x5EED_F1A0)
            let count = Int(size.width * size.height / 7)
            for _ in 0..<count {
                let x = Double.random(in: 0..<size.width, using: &rng)
                let y = Double.random(in: 0..<size.height, using: &rng)
                let light = Bool.random(using: &rng)
                let alpha = Double.random(in: 0.02...0.10, using: &rng)
                context.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)),
                             with: .color(light ? Color.white.opacity(alpha * 2) : Color.black.opacity(alpha)))
            }
        }
        .drawingGroup()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// SplitMix64 — tiny deterministic RNG for the grain.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Oversized italic "UP" bleeding off the bottom-right corner — the app icon's mark as texture.
struct BrandWatermark: View {
    var body: some View {
        GeometryReader { proxy in
            Text("UP")
                .font(.system(size: proxy.size.height * 0.62, weight: .black).italic())
                .foregroundStyle(AppColors.textOnPrimary.opacity(0.07))
                .fixedSize()
                .position(x: proxy.size.width * 0.80, y: proxy.size.height * 0.80)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

// MARK: - Masthead figure

/// Heavy italic, tight, oversized — scales with Dynamic Type from a 54 pt base.
struct MastheadFont {
    static func font(size: CGFloat) -> Font { .system(size: size, weight: .heavy).italic() }
}

// MARK: - Segmented progress

/// One segment per installment: paid = green, next = outlined, rest = quiet track.
struct SegmentedProgress: View {
    let total: Int
    let paid: Int
    var shown = true

    var body: some View {
        HStack(spacing: total > 24 ? 2 : 4) {
            ForEach(0..<max(total, 1), id: \.self) { index in
                Capsule()
                    .fill(fill(index))
                    .overlay {
                        if index == paid {
                            Capsule().strokeBorder(AppColors.primaryFill, lineWidth: 1.5)
                        }
                    }
            }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }

    private func fill(_ index: Int) -> Color {
        if index < paid { return shown ? AppColors.primaryFill : AppColors.primarySoft }
        return index == paid ? AppColors.primarySoft : AppColors.hairline
    }
}

// MARK: - Dateline

/// "БЯМБА · 12-Р САРЫН 6" — the masthead dateline. Built from calendar components:
/// `mn_MN` formats months as Roman numerals, which customers don't use.
enum Dateline {
    static let weekdays = ["Ням", "Даваа", "Мягмар", "Лхагва", "Пүрэв", "Баасан", "Бямба"]

    static func text(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.weekday, .month, .day], from: date)
        let weekday = weekdays[((c.weekday ?? 1) - 1) % 7]
        return "\(weekday) · \(c.month ?? 1)-р сарын \(c.day ?? 1)"
    }
}
