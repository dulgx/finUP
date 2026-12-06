import SwiftUI

/// First-launch intro: three short pages, skippable (FR-004, FR-005), legal links on the last (FR-007).
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var page = 0
    @State private var openDocument: RequiredConsent?

    private struct Page: Identifiable {
        let id: Int
        let kicker: String
        let title: String
        let message: String
        let symbol: String
    }

    private let pages = [
        Page(id: 0, kicker: "01 · Хялбар", title: "Зээлээ утаснаасаа",
             message: "Хүсэлт гаргах, гэрээ байгуулах, төлөх — бүгд нэг апп-д. Салбарт очих шаардлагагүй.",
             symbol: "iphone.gen3"),
        Page(id: 1, kicker: "02 · Ил тод", title: "Нийт төлөх дүнгээ урьдчилан мэд",
             message: "Хүү, шимтгэл, төлбөрийн хуваарийг гэрээ байгуулахаас өмнө бүрэн харуулна.",
             symbol: "eye"),
        Page(id: 2, kicker: "03 · Аюулгүй", title: "Таны мэдээлэл хамгаалагдсан",
             message: "Нууц код болон Face ID-ээр нэвтэрч, мэдээллийг шифрлэн хадгална.",
             symbol: "lock.shield"),
    ]

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                FinUPWordmark()
                Spacer()
                if !isLast {
                    Button("Алгасах", action: onFinish)
                        .font(AppTypography.supporting.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .frame(minHeight: AppHitTarget.minimum)
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .frame(minHeight: AppHitTarget.minimum)

            TabView(selection: $page) {
                ForEach(pages) { page in
                    pageView(page).tag(page.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: AppSpacing.md) {
                PageIndicator(count: pages.count, current: page)
                AppButton(title: isLast ? "Эхлэх" : "Дараах",
                          systemImage: isLast ? "arrow.up.right" : "arrow.right") {
                    if isLast { onFinish() } else { withAnimation(AppMotion.standard) { page += 1 } }
                }
                legalLinks
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.md)
        }
        .background(AppColors.background)
        .sheet(item: $openDocument) { LegalDocumentSheet(document: $0) }
    }

    private func pageView(_ page: Page) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xl) {
            // The masthead of the page: the brand surface carries a single oversized symbol.
            Image(systemName: page.symbol)
                .font(.system(size: 88, weight: .semibold))
                .foregroundStyle(AppColors.textOnPrimary)
                .frame(maxWidth: .infinity, minHeight: 220)
                .mastheadCard()
                .accessibilityHidden(true)
            AuthHeader(kicker: page.kicker, title: page.title, message: page.message)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.screenMargin)
        .padding(.top, AppSpacing.lg)
    }

    private var legalLinks: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach(PublicDocuments.all) { document in
                Button(document.title) { openDocument = document }
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .underline()
                    .frame(minHeight: AppHitTarget.minimum)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Capsule page dots: the current page is a wide green bar.
private struct PageIndicator: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? AppColors.primaryFill : AppColors.hairline)
                    .frame(width: index == current ? 24 : 8, height: 8)
            }
        }
        .animation(AppMotion.standard, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Хуудас \(current + 1) / \(count)")
    }
}

#Preview { OnboardingView {} }
