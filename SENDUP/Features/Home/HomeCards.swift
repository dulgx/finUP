import SwiftUI

// Home bento cards. Each card: one purpose, one primary metric, one action (§4.5).

// MARK: - Header

struct HomeHeader: View {
    let firstName: String
    var onAvatar: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.md) {
            // Greeting + name read as one line of copy.
            VStack(alignment: .leading, spacing: 0) {
                Text("Сайн байна уу,")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                Text(firstName)
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: AppSpacing.md)
            Button(action: onAvatar) {
                Text(String(firstName.prefix(1)))
                    .font(AppTypography.cardTitle.weight(.heavy).italic())
                    .foregroundStyle(AppColors.textOnPrimary)
                    .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                    .background(AppColors.mint, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Профайл")
        }
    }
}

// MARK: - Active loan

struct OutstandingBalanceCard: View {
    let loan: Loan
    var emphasis: CardEmphasis = .featured
    /// Leaves room in the header for the eye that `BalanceCardLink` lays over the card.
    var reservesDiscreetToggle = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .center) {
                BentoCardHeader(title: "Зээлийн үлдэгдэл")
                Spacer(minLength: AppSpacing.xs)
                if reservesDiscreetToggle { Color.clear.frame(width: AppHitTarget.minimum, height: 1) }
            }
            AmountView(value: loan.outstanding,
                       font: emphasis == .featured ? AppTypography.display : AppTypography.metric)
            LoanStatusLine(status: loan.status)
            Divider().overlay(AppColors.hairline)
            HStack {
                AsOfLabel(date: loan.asOf)
                Spacer()
                HStack(spacing: AppSpacing.xxs) {
                    Text("Дэлгэрэнгүй")
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                }
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
            }
        }
        .bentoCard(emphasis)
        .contentShape(Rectangle())
    }
}

/// Balance card that opens the loan, with the discreet-mode eye on the figure it hides.
/// The eye is an overlay sibling, not inside the link: a Button nested in a NavigationLink's
/// label never receives the tap.
struct BalanceCardLink: View {
    let loan: Loan
    var emphasis: CardEmphasis = .featured

    private var inset: CGFloat { emphasis == .featured ? AppSpacing.featuredPadding : AppSpacing.cardPadding }

    var body: some View {
        NavigationLink(value: loan) {
            OutstandingBalanceCard(loan: loan, emphasis: emphasis, reservesDiscreetToggle: true)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            DiscreetModeToggle()
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(AppColors.textSecondary)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                // Centre the 44pt target on the header line.
                .padding(.top, inset - 14)
                .padding(.trailing, inset - 12)
        }
    }
}

/// Quiet status for the normal state (dot + label); anything that needs attention keeps the full badge.
struct LoanStatusLine: View {
    let status: LoanStatus

    var body: some View {
        if status == .active {
            let badge = status.badge
            HStack(spacing: AppSpacing.xs) {
                Circle().fill(badge.tone.colors.fill).frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(badge.label)
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Төлөв: \(badge.label)")
        } else {
            StatusBadge(status)
        }
    }
}

struct NextPaymentCard: View {
    let installment: Installment

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: "Дараагийн төлөлт")
            AmountView(value: installment.amount)
            Text("\(installment.number)-р төлөлт")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
        .bentoCard()
    }
}

struct DueDateCard: View {
    let installment: Installment
    var now: Date = .now

    var body: some View {
        let countdown = DueCountdown.text(dueDate: installment.dueDate, now: now)
        let isSoon = (Calendar.current.dateComponents([.day], from: now, to: installment.dueDate).day ?? 99) <= 3
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: "Төлөх өдөр")
            Text(DueCountdown.dateText(installment.dueDate))
                .financialFont(AppTypography.metric)
                .foregroundStyle(AppColors.textPrimary)
            Text(countdown)
                .font(AppTypography.footnote.weight(isSoon ? .semibold : .regular))
                .foregroundStyle(isSoon ? AppColors.warning.text : AppColors.textSecondary)
        }
        .bentoCard()
    }
}

struct RepaymentProgressCard: View {
    let loan: Loan
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: "Төлөлтийн явц")
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColors.primarySoft)
                    Capsule().fill(AppColors.primaryFill)
                        .frame(width: proxy.size.width * (shown ? loan.repaymentProgress : 0))
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                stat(value: "\(loan.paidInstallments)", label: "төлөлт хийсэн")
                stat(value: "\(loan.remainingInstallments)", label: "төлөлт үлдсэн")
                stat(value: PercentFormat.text(loan.paidPrincipalPercent), label: "үндсэн зээл төлөгдсөн")
            }
            HStack {
                Text("Төлсөн үндсэн зээл")
                Spacer()
                Text("\(MoneyFormat.amount(loan.paidPrincipal, hidden: hideBalances)) / \(MoneyFormat.amount(loan.principal, hidden: hideBalances))")
                    .monospacedDigit()
            }
            .font(AppTypography.footnote)
            .foregroundStyle(AppColors.textSecondary)
        }
        .bentoCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Төлөлтийн явц: \(loan.paidInstallments) төлөлт хийсэн, \(loan.remainingInstallments) үлдсэн. "
                            + "Үндсэн зээлийн \(PercentFormat.text(loan.paidPrincipalPercent)) буюу "
                            + "\(MoneyFormat.spoken(loan.paidPrincipal, hidden: hideBalances)) төлөгдсөн.")
        .onAppear {
            // Restrained, once (§10). Reduce Motion: no animation.
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.6)) { shown = true }
        }
    }

    private func stat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .financialFont(AppTypography.metric)
                .foregroundStyle(AppColors.textPrimary)
            Text(label)
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Overdue (Part II §20C)

struct OverdueHeroCard: View {
    let loan: Loan
    let overdue: OverdueInfo
    let onPay: () -> Void
    let onHelp: () -> Void
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.xs) {
                StatusBadge(LoanStatus.overdue)
                Text("\(overdue.daysOverdue) хоног")
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.danger.text)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("Хугацаа хэтэрсэн дүн")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textPrimary)
                AmountView(value: overdue.amount, font: AppTypography.display)
            }
            Text(chargesText)
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            BentoRow {
                AppButton(title: "Одоо төлөх", systemImage: "arrow.left.arrow.right", action: onPay)
                AppButton(title: "Тусламж", systemImage: "questionmark.bubble", variant: .secondary, action: onHelp)
            }
        }
        .bentoCard(.featured, background: AppColors.danger.tint)
    }

    /// Never invent penalty amounts (FR §8.5) — only show charges the loan system confirmed.
    private var chargesText: String {
        if let charges = overdue.confirmedCharges {
            "Үүнд хугацаа хэтрүүлсний хүү \(MoneyFormat.amount(charges, hidden: hideBalances)) багтсан."
        } else {
            "Нэмэгдэл хүүг зээлийн систем тооцоолсны дараа энд харагдана."
        }
    }
}

// MARK: - New customer (Part II §20A)

struct AvailableLimitCard: View {
    let eligibility: Eligibility?
    let onApply: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Боломжит зээлийн хэмжээ", systemImage: "sparkles")
            if let limit = eligibility?.indicativeLimit {
                AmountView(value: limit, provenance: .indicative, font: AppTypography.display)
            } else {
                Text("Зээлийн боломжоо шалгаарай")
                    .font(AppTypography.sectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
            }
            if let explanation = eligibility?.explanation, !explanation.isEmpty {
                Text(explanation)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            AppButton(title: eligibility?.indicativeLimit == nil ? "Боломжоо шалгах" : "Зээл авах",
                      systemImage: "arrow.up.right", action: onApply)
        }
        .bentoCard(.featured)
    }
}

/// Brand highlight — the only gradient on Home, and never shown in overdue state (§2.5).
struct BrandPromoCard: View {
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("Танд зориулсан боломж").font(AppTypography.supporting)
                Text("UP your life.").font(AppTypography.heroTitle)
            }
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.system(size: AppIconSize.xl, weight: .heavy))
                .accessibilityHidden(true)
        }
        .foregroundStyle(AppColors.textOnPrimary)
        .padding(AppSpacing.featuredPadding)
        .background(AppGradient.brand, in: AppRadius.shape(AppRadius.feature))
        .accessibilityElement(children: .combine)
    }
}

struct ProductsCard: View {
    let products: [LoanProduct]
    let onSelect: (LoanProduct) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: "Зээлийн бүтээгдэхүүн")
            ForEach(products) { product in
                Button { onSelect(product) } label: { row(product) }
                    .buttonStyle(.plain)
                if product.id != products.last?.id {
                    Divider().overlay(AppColors.hairline)
                }
            }
        }
        .bentoCard()
    }

    private func row(_ product: LoanProduct) -> some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: product.id == "salary" ? "briefcase.fill" : "bag.fill")
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .background(AppColors.primarySoft, in: AppRadius.shape(AppRadius.md))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(product.name).font(AppTypography.cardTitle).foregroundStyle(AppColors.textPrimary)
                Text("\(MoneyFormat.amount(product.maxAmount)) хүртэл · сарын \(product.monthlyRateFromPercent.formatted())%-аас")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Application in progress

struct ApplicationStatusCard: View {
    let application: ApplicationSummary
    var emphasis: CardEmphasis = .featured

    private static let steps = ["Илгээсэн", "Шалгаж байна", "Шийдвэр", "Гэрээ", "Олголт"]

    private var currentStep: Int {
        switch application.status {
        case .draft, .informationRequired, .submitted: 0
        case .verificationPending, .underReview:        1
        case .approved:                                 2
        case .disbursing, .failed:                      4
        default:                                        0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                BentoCardHeader(title: "Зээлийн хүсэлт", systemImage: "doc.text")
                Spacer()
                StatusBadge(application.status)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                AmountView(value: application.requestedAmount,
                           font: emphasis == .featured ? AppTypography.display : AppTypography.metric)
                Text("\(application.productName) · \(application.termMonths) сар")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
            }
            stepper
            if let nextStep = application.nextStep {
                Text(nextStep)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Хүсэлтийн дугаар: \(application.reference)")
                .font(AppTypography.caption.monospaced())
                .foregroundStyle(AppColors.textSecondary)
                .textSelection(.enabled)
        }
        .bentoCard(emphasis)
    }

    private var stepper: some View {
        HStack(alignment: .top, spacing: AppSpacing.xxs) {
            ForEach(Self.steps.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Capsule()
                        .fill(index <= currentStep ? AppColors.primaryFill : AppColors.hairline)
                        .frame(height: 6)
                    Text(Self.steps[index])
                        .font(AppTypography.caption)
                        .foregroundStyle(index == currentStep ? AppColors.textPrimary : AppColors.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Алхам \(currentStep + 1) / \(Self.steps.count): \(Self.steps[currentStep])")
    }
}

// MARK: - Completed (Part II §20D)

struct CompletedLoanCard: View {
    let loan: Loan
    let onContract: () -> Void
    let onHistory: () -> Void
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                BentoCardHeader(title: loan.productName, systemImage: "checkmark.seal")
                Spacer()
                StatusBadge(loan.status)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("Зээл бүрэн төлөгдөж хаагдлаа")
                    .font(AppTypography.sectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Text("Гэрээ \(loan.contractNumber) · \(MoneyFormat.amount(loan.principal, hidden: hideBalances))")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
            BentoRow {
                AppButton(title: "Гэрээ", systemImage: "doc.text", variant: .secondary, action: onContract)
                AppButton(title: "Түүх", systemImage: "clock.arrow.circlepath", variant: .secondary, action: onHistory)
            }
        }
        .bentoCard(.featured)
    }
}

// MARK: - Shared

struct RecentActivityCard: View {
    let items: [ActivityItem]
    var onSeeAll: (() -> Void)?
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: "Сүүлийн гүйлгээ")
            ForEach(items) { item in
                row(item)
                Divider().overlay(AppColors.hairline)
            }
            if let onSeeAll {
                Button(action: onSeeAll) {
                    HStack(spacing: AppSpacing.xxs) {
                        Text("Бүх гүйлгээ харах")
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                    }
                    .font(AppTypography.supporting.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .frame(maxWidth: .infinity, minHeight: AppHitTarget.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .bentoCard()
    }

    /// Title, then "2026.11.17 · Амжилттай" — date and outcome on one line, amount on the right.
    private func row(_ item: ActivityItem) -> some View {
        let badge = item.status.badge
        let isIncoming = item.amount > 0
        return HStack(alignment: .center, spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(item.title)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: AppSpacing.xxs) {
                    Text(ActivityDateFormat.numeric(item.date))
                        .foregroundStyle(AppColors.textSecondary)
                        .monospacedDigit()
                    Text("·").foregroundStyle(AppColors.textSecondary).accessibilityHidden(true)
                    // Succeeded reads as quiet text; anything else takes its tone color.
                    Text(badge.label)
                        .foregroundStyle(item.status == .succeeded ? AppColors.textSecondary : badge.tone.colors.text)
                        .fontWeight(item.status == .succeeded ? .regular : .semibold)
                }
                .font(AppTypography.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            AmountView(value: item.amount, font: AppTypography.body.weight(.bold), signed: true)
                .fixedSize()
        }
        .padding(.vertical, AppSpacing.xxs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(isIncoming ? "Орлого" : "Зарлага") "
                            + "\(MoneyFormat.spoken(item.amount.magnitude, hidden: hideBalances)), "
                            + "\(ActivityDateFormat.numeric(item.date)), \(badge.label)")
    }
}

/// "2026.11.17" — numeric, locale-independent (mn_MN would give Roman-numeral months).
enum ActivityDateFormat {
    static func numeric(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d.%02d.%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Secondary payment action, visibly a different kind of action than "Төлөлт хийх".
struct ExtraPaymentRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "plus.circle")
                    .font(.system(size: AppIconSize.lg, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text("Нэмэлт төлөлт")
                        .font(AppTypography.body.weight(.semibold))
                        .foregroundStyle(AppColors.textPrimary)
                    Text("Хуваарьт төлөлтөөс гадна үндсэн зээлээ эрт төлөх")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(AppTypography.caption.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .bentoCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ShortcutTile: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Image(systemName: systemImage)
                    .font(.system(size: AppIconSize.lg, weight: .semibold))
                    .foregroundStyle(AppColors.primaryText)
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .bentoCard()
        }
        .buttonStyle(.plain)
    }
}
