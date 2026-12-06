import SwiftUI

/// Phase 01 visual check: every design token on one screen, in Light and Dark.
/// Not a production component — remove from the root once Home (Phase 03) exists.
struct TokenGalleryView: View {
    var body: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.sectionGap) {
                    section("Гадаргуу ба текст") { surfaceSwatches }
                    section("Брэнд") { brandSwatches }
                    section("Төлөв") { statusRows }
                    section("Типографи") { typeScale }
                    section("Мөнгөн дүн") { moneySamples }
                    section("Радиус") { radiusSamples }
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.vertical, AppSpacing.md)
            }
        .background(AppColors.background)
        .navigationTitle("Tokens")
    }

    // MARK: Sections

    private var surfaceSwatches: some View {
        VStack(spacing: AppSpacing.xs) {
            swatch("background", AppColors.background, text: AppColors.textPrimary)
            swatch("surface", AppColors.surface, text: AppColors.textPrimary)
            swatch("surfaceElevated", AppColors.surfaceElevated, text: AppColors.textPrimary)
            swatch("textSecondary on surface", AppColors.surface, text: AppColors.textSecondary)
        }
    }

    private var brandSwatches: some View {
        VStack(spacing: AppSpacing.xs) {
            swatch("primaryFill + textOnPrimary", AppColors.primaryFill, text: AppColors.textOnPrimary)
            swatch("primaryFillPressed", AppColors.primaryFillPressed, text: AppColors.textOnPrimary)
            swatch("primarySoft + primaryText", AppColors.primarySoft, text: AppColors.primaryText)
            swatch("primaryText on surface", AppColors.surface, text: AppColors.primaryText)
            swatch("mint + textOnPrimary", AppColors.mint, text: AppColors.textOnPrimary)
            swatch("lavender + textOnPrimary", AppColors.lavender, text: AppColors.textOnPrimary)
            brandBanner
        }
    }

    /// Gradient is for brand highlights only (§2.5).
    private var brandBanner: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
            Text("Танд зориулсан боломж").font(AppTypography.supporting)
            Text("UP your life.").font(AppTypography.sectionTitle)
        }
        .foregroundStyle(AppColors.textOnPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.featuredPadding)
        .background(AppGradient.brand, in: AppRadius.shape(AppRadius.feature))
    }

    private var statusRows: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            statusRow("Батлагдсан", "checkmark.circle.fill", AppColors.success)
            statusRow("Хүлээгдэж буй", "clock.fill", AppColors.warning)
            statusRow("Хугацаа хэтэрсэн", "exclamationmark.triangle.fill", AppColors.danger)
            statusRow("Шалгаж байна", "magnifyingglass.circle.fill", AppColors.info)
            statusRow("Ноорог", "doc.fill", AppColors.neutral)
        }
    }

    private var typeScale: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(MoneyFormat.amount(10_000_000)).financialFont(AppTypography.display)
            Text("Page Title").font(AppTypography.pageTitle)
            Text("Section Title").font(AppTypography.sectionTitle)
            Text("Card Title").font(AppTypography.cardTitle)
            Text(MoneyFormat.amount(450_000)).financialFont(AppTypography.metric)
            Text("Body — Зээлийн нөхцөл").font(AppTypography.body)
            Text("Supporting — Дэлгэрэнгүй").font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
            Text("Footnote — Тооцоолсон дүн").font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
            Text("Caption — 12-р сарын 15").font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
        }
        .foregroundStyle(AppColors.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.cardPadding)
        .background(AppColors.surface, in: AppRadius.shape(AppRadius.card))
    }

    private var moneySamples: some View {
        VStack(spacing: AppSpacing.xs) {
            moneyRow("Төлөлт", MoneyFormat.signed(-450_000))
            moneyRow("Зээл олгосон", MoneyFormat.signed(5_000_000))
            moneyRow("Нуусан", MoneyFormat.masked)
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColors.surface, in: AppRadius.shape(AppRadius.card))
    }

    private var radiusSamples: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach([("sm", AppRadius.sm), ("md", AppRadius.md), ("lg", AppRadius.lg),
                     ("xl", AppRadius.xl), ("2xl", AppRadius.xxl)], id: \.0) { name, r in
                AppRadius.shape(r)
                    .fill(AppColors.primarySoft)
                    .frame(height: 64)
                    .overlay(Text(name).font(AppTypography.caption).foregroundStyle(AppColors.primaryText))
            }
        }
    }

    // MARK: Building blocks

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(title)
                .font(AppTypography.sectionTitle)
                .foregroundStyle(AppColors.textPrimary)
            content()
        }
    }

    private func swatch(_ name: String, _ fill: Color, text: Color) -> some View {
        Text(name)
            .font(AppTypography.supporting)
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: AppHitTarget.minimum, alignment: .leading)
            .padding(.horizontal, AppSpacing.md)
            .background(fill, in: AppRadius.shape(AppRadius.control))
            .overlay(AppRadius.shape(AppRadius.control).stroke(AppColors.hairline, lineWidth: 0.5))
    }

    private func statusRow(_ label: String, _ icon: String, _ status: AppColors.Status) -> some View {
        HStack(spacing: AppSpacing.sm) {
            // Badge: tint background + text color, icon + label (never color alone)
            Label(label, systemImage: icon)
                .font(AppTypography.caption.weight(.semibold))
                .foregroundStyle(status.text)
                .padding(.horizontal, AppSpacing.sm)
                .padding(.vertical, AppSpacing.xxs + 2)
                .background(status.tint, in: Capsule())
            Spacer()
            // Fill + decor swatches
            Circle().fill(status.fill).frame(width: AppIconSize.lg)
            Capsule().fill(status.decor).frame(width: 48, height: 8)
        }
    }

    private func moneyRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(AppTypography.body).foregroundStyle(AppColors.textPrimary)
            Spacer()
            Text(value).financialFont(AppTypography.body.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
        }
    }
}

#Preview("Light") { NavigationStack { TokenGalleryView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { TokenGalleryView() }.preferredColorScheme(.dark) }
#Preview("AX3") { NavigationStack { TokenGalleryView() }.dynamicTypeSize(.accessibility3) }
