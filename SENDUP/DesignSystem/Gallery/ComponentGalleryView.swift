import SwiftUI

/// Phase 02 visual check: every core component and its states.
/// The first section is a mock active-loan dashboard built only from these components.
struct ComponentGalleryView: View {
    @State private var isLoadingPay = false
    @State private var isLoadingData = false
    @State private var isOffline = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.sectionGap) {
                controls
                if isOffline { OfflineBanner(lastUpdated: .now.addingTimeInterval(-600)) }
                section("Bento — идэвхтэй зээл") { dashboard }
                section("Товч") { buttons }
                section("Дүнгийн эх сурвалж") { provenance }
                section("Төлөв") { statuses }
                section("Хоосон / Алдаа") { feedback }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.vertical, AppSpacing.md)
        }
        .background(AppColors.background)
        .navigationTitle("Components")
        .toolbar { DiscreetModeToggle() }
    }

    // MARK: Demo controls

    private var controls: some View {
        VStack(spacing: AppSpacing.xs) {
            Toggle("Skeleton ачаалал", isOn: $isLoadingData)
            Toggle("Offline горим", isOn: $isOffline)
        }
        .font(AppTypography.supporting)
        .tint(AppColors.primaryFill)
        .bentoCard()
    }

    // MARK: Bento dashboard

    private var dashboard: some View {
        VStack(spacing: AppSpacing.cardGap) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                HStack {
                    BentoCardHeader(title: "Үлдэгдэл", systemImage: "banknote")
                    Spacer()
                    StatusBadge(LoanStatus.active)
                }
                AmountView(value: 6_500_000, font: AppTypography.display)
                AsOfLabel(date: .now.addingTimeInterval(-120))
            }
            .bentoCard(.featured)

            BentoRow {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    BentoCardHeader(title: "Дараагийн төлөлт")
                    AmountView(value: 450_000)
                }
                .bentoCard()

                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    BentoCardHeader(title: "Төлөх өдөр")
                    Text("12-р сарын 15")
                        .financialFont(AppTypography.metric)
                        .foregroundStyle(AppColors.textPrimary)
                    Text("9 хоног үлдсэн")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
                .bentoCard()
            }

            BentoRow {
                AppButton(title: "Төлөлт хийх", systemImage: "arrow.left.arrow.right",
                          isLoading: isLoadingPay) { simulatePayment() }
                AppButton(title: "Нэмэлт төлөлт", systemImage: "plus.circle", variant: .secondary) {}
            }

            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                BentoCardHeader(title: "Сүүлийн гүйлгээ")
                activityRow("Төлөлт", value: -450_000, status: .succeeded)
                Divider().overlay(AppColors.hairline)
                activityRow("Төлөлт", value: -450_000, status: .processing)
                Divider().overlay(AppColors.hairline)
                activityRow("Зээл олгосон", value: 5_000_000, status: .succeeded)
            }
            .bentoCard()

            noticeCard
        }
        .skeleton(isLoadingData)
    }

    private func activityRow(_ title: String, value: Decimal, status: PaymentStatus) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(title).font(AppTypography.body).foregroundStyle(AppColors.textPrimary)
                StatusBadge(status)
            }
            Spacer()
            AmountView(value: value, font: AppTypography.body.weight(.semibold), signed: true)
                .fixedSize()
        }
    }

    /// Notice card: status tint background, shown only when attention is needed.
    private var noticeCard: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppColors.danger.text)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Хугацаа хэтэрсэн төлөлт")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(AppColors.danger.text)
                Text("12 хоног хэтэрсэн. Нэмэгдэл хүүг зээлийн системээс баталгаажуулна.")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textPrimary)
                AppButton(title: "Одоо төлөх", variant: .destructive, fullWidth: false) {}
            }
        }
        .bentoCard(background: AppColors.danger.tint)
    }

    // MARK: Buttons

    private var buttons: some View {
        VStack(spacing: AppSpacing.sm) {
            ForEach(AppButtonVariant.allCases, id: \.self) { variant in
                AppButton(title: "\(variant)".capitalized, variant: variant) {}
            }
            AppButton(title: "Disabled", action: {}).disabled(true)
            AppButton(title: "Loading", isLoading: true, action: {})
            HStack(spacing: AppSpacing.sm) {
                AppIconButton(systemImage: "doc.text", accessibilityLabel: "Гэрээ харах") {}
                AppIconButton(systemImage: "square.and.arrow.down", accessibilityLabel: "Баримт татах") {}
                AppIconButton(systemImage: "questionmark", accessibilityLabel: "Тусламж") {}
            }
        }
    }

    // MARK: Provenance

    private var provenance: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            ForEach(AmountProvenance.allCases, id: \.self) { kind in
                AmountView(value: 2_450_000, provenance: kind)
            }
        }
        .bentoCard()
    }

    // MARK: Statuses

    private var statuses: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            statusGroup("Хүсэлт", ApplicationStatus.allCases.map(\.badge))
            statusGroup("Зээл", LoanStatus.allCases.map(\.badge))
            statusGroup("Төлбөр", PaymentStatus.allCases.map(\.badge))
        }
    }

    private func statusGroup(_ title: String, _ badges: [BadgeStatus]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(title).font(AppTypography.footnote.weight(.semibold)).foregroundStyle(AppColors.textSecondary)
            FlowLayout(spacing: AppSpacing.xs) {
                ForEach(badges, id: \.self) { StatusBadge(status: $0) }
            }
        }
    }

    // MARK: Feedback

    private var feedback: some View {
        VStack(spacing: AppSpacing.cardGap) {
            EmptyStateView(systemImage: "list.bullet.rectangle", title: "Гүйлгээ алга",
                           message: "Зээл авсны дараа таны гүйлгээ энд харагдана.",
                           actionTitle: "Зээлийн бүтээгдэхүүн үзэх") {}
                .bentoCard()
            ErrorStateView(message: "Мэдээллийг ачаалж чадсангүй. Таны төлбөр давхардахгүй.",
                           reference: "SND-7F3A-21C9") {}
                .bentoCard()
        }
    }

    // MARK: Helpers

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(title).font(AppTypography.sectionTitle).foregroundStyle(AppColors.textPrimary)
            content()
        }
    }

    private func simulatePayment() {
        isLoadingPay = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            isLoadingPay = false
        }
    }
}

/// Wrapping row layout for badge groups.
private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

#Preview("Light") { NavigationStack { ComponentGalleryView() } }
#Preview("Dark") { NavigationStack { ComponentGalleryView() }.preferredColorScheme(.dark) }
#Preview("AX3") { NavigationStack { ComponentGalleryView() }.dynamicTypeSize(.accessibility3) }
