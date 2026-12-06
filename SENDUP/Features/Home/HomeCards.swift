import SwiftUI

// Home bento cards. Each card: one purpose, one primary metric, one action (§4.5).

// MARK: - Header

struct HomeHeader: View {
    let firstName: String
    var now: Date = .now
    var onAvatar: () -> Void = {}

    var body: some View {
        HStack(alignment: .bottom, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Kicker(text: Dateline.text(now))
                    .padding(.bottom, AppSpacing.xs)
                Text("Сайн байна уу,")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                Text(firstName)
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .tracking(-0.5)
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

    private var isMasthead: Bool { emphasis == .featured }
    private var inset: CGFloat { isMasthead ? AppSpacing.featuredPadding : AppSpacing.cardPadding }

    var body: some View {
        NavigationLink(value: loan) {
            if isMasthead {
                MastheadBalanceCard(loan: loan)
            } else {
                OutstandingBalanceCard(loan: loan, emphasis: emphasis, reservesDiscreetToggle: true)
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            DiscreetModeToggle()
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(isMasthead ? AppColors.textOnPrimary : AppColors.textSecondary)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                // Centre the 44pt target on the header line.
                .padding(.top, inset - 14)
                .padding(.trailing, inset - 12)
        }
    }
}

/// The Home masthead: the balance as the loudest object on the screen.
struct MastheadBalanceCard: View {
    let loan: Loan
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 54

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                Kicker(text: "Зээлийн үлдэгдэл")
                Spacer(minLength: AppSpacing.xs)
                Color.clear.frame(width: AppHitTarget.minimum, height: 1)
            }
            AmountView(value: loan.outstanding, font: MastheadFont.font(size: min(figureSize, 96)))
                .tracking(-1.5)
                .padding(.vertical, AppSpacing.xs)
            HStack(spacing: AppSpacing.sm) {
                LoanStatusLine(status: loan.status)
                Text("·").foregroundStyle(AppColors.textOnPrimaryMuted).accessibilityHidden(true)
                Text("\(loan.productName)")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textOnPrimaryMuted)
                    .lineLimit(1)
            }
            HStack {
                AsOfLabel(date: loan.asOf)
                Spacer()
                HStack(spacing: AppSpacing.xxs) {
                    Text("Дэлгэрэнгүй")
                    Image(systemName: "arrow.up.right").accessibilityHidden(true)
                }
                .font(AppTypography.supporting.weight(.bold))
                .foregroundStyle(AppColors.textOnPrimary)
            }
            .padding(.top, AppSpacing.xs)
        }
        .mastheadCard()
        .contentShape(Rectangle())
    }
}

/// Quiet status for the normal state (dot + label); anything that needs attention keeps the full badge.
struct LoanStatusLine: View {
    let status: LoanStatus
    @Environment(\.onBrandSurface) private var onBrand

    var body: some View {
        if status == .active {
            let badge = status.badge
            HStack(spacing: AppSpacing.xs) {
                Circle().fill(onBrand ? AppColors.textOnPrimary : badge.tone.colors.fill).frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(badge.label)
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.secondaryText(onBrand: onBrand))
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
            // Short label: a tracked kicker must fit a half-width card on one line.
            BentoCardHeader(title: "Төлөх дүн")
            Spacer(minLength: 0)
            AmountView(value: installment.amount, font: AppTypography.sectionTitle.weight(.heavy))
                .tracking(-0.5)
            Text("\(installment.number)-р төлөлт")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
        .bentoCard()
    }
}

/// Calendar-leaf due date: month as a kicker, the day as an oversized numeral.
struct DueDateCard: View {
    let installment: Installment
    var now: Date = .now
    @ScaledMetric(relativeTo: .largeTitle) private var daySize: CGFloat = 56

    var body: some View {
        let countdown = DueCountdown.text(dueDate: installment.dueDate, now: now)
        let isSoon = (Calendar.current.dateComponents([.day], from: now, to: installment.dueDate).day ?? 99) <= 3
        let day = Calendar.current.component(.day, from: installment.dueDate)
        let month = Calendar.current.component(.month, from: installment.dueDate)
        VStack(alignment: .leading, spacing: 0) {
            BentoCardHeader(title: "\(month)-р сар")
            Text("\(day)")
                .font(MastheadFont.font(size: min(daySize, 88)))
                .monospacedDigit()
                .tracking(-2)
                .foregroundStyle(AppColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(countdown)
                .font(AppTypography.footnote.weight(.semibold))
                .foregroundStyle(isSoon ? AppColors.warning.text : AppColors.primaryText)
        }
        .bentoCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Төлөх өдөр: \(DueCountdown.dateText(installment.dueDate)), \(countdown)")
    }
}

struct RepaymentProgressCard: View {
    let loan: Loan
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 44

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            BentoCardHeader(title: "Төлөлтийн явц")
            HStack(alignment: .lastTextBaseline, spacing: AppSpacing.sm) {
                Text(PercentFormat.text(loan.paidPrincipalPercent))
                    .font(MastheadFont.font(size: min(figureSize, 72)))
                    .monospacedDigit()
                    .tracking(-1.5)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("үндсэн зээл\nтөлөгдсөн")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SegmentedProgress(total: loan.schedule.count, paid: loan.paidInstallments, shown: shown)
            HStack {
                Text("**\(loan.paidInstallments)** хийсэн · **\(loan.remainingInstallments)** үлдсэн")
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
    /// New customers: this card is the screen's brand masthead. Elsewhere (after a closed loan)
    /// it stays a standard card so it never outshines the closure record (§20D).
    var isMasthead = false
    let onApply: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 54

    var body: some View {
        let content = VStack(alignment: .leading, spacing: AppSpacing.md) {
            Kicker(text: "Боломжит зээлийн хэмжээ")
            if let limit = eligibility?.indicativeLimit {
                AmountView(value: limit, provenance: .indicative,
                           font: isMasthead ? MastheadFont.font(size: min(figureSize, 96)) : AppTypography.display)
                    .tracking(isMasthead ? -1.5 : 0)
            } else {
                Text("Зээлийн боломжоо шалгаарай")
                    .font(isMasthead ? AppTypography.heroTitle : AppTypography.sectionTitle)
                    .foregroundStyle(isMasthead ? AppColors.textOnPrimary : AppColors.textPrimary)
            }
            if let explanation = eligibility?.explanation, !explanation.isEmpty {
                Text(explanation)
                    .font(AppTypography.footnote)
                    .foregroundStyle(isMasthead ? AppColors.textOnPrimaryMuted : AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // On green the action is a white button: a green button would vanish into the card.
            AppButton(title: eligibility?.indicativeLimit == nil ? "Боломжоо шалгах" : "Зээл авах",
                      systemImage: "arrow.up.right", variant: isMasthead ? .secondary : .primary,
                      action: onApply)
        }
        if isMasthead {
            content.mastheadCard()
        } else {
            content.bentoCard(.featured)
        }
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
    /// Home hero while an application is in progress: the screen's brand masthead.
    var isMasthead = false
    @ScaledMetric(relativeTo: .largeTitle) private var figureSize: CGFloat = 54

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
        let content = VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                if isMasthead {
                    Kicker(text: "Зээлийн хүсэлт")
                } else {
                    BentoCardHeader(title: "Зээлийн хүсэлт", systemImage: "doc.text")
                }
                Spacer()
                StatusBadge(application.status)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                AmountView(value: application.requestedAmount, font: amountFont)
                    .tracking(isMasthead ? -1.5 : 0)
                Text("\(application.productName) · \(application.termMonths) сар")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.secondaryText(onBrand: isMasthead))
            }
            stepper
            if let nextStep = application.nextStep {
                Text(nextStep)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.text(onBrand: isMasthead))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Хүсэлтийн дугаар: \(application.reference)")
                .font(AppTypography.caption.monospaced())
                .foregroundStyle(AppColors.secondaryText(onBrand: isMasthead))
                .textSelection(.enabled)
        }
        if isMasthead {
            content.mastheadCard()
        } else {
            content.bentoCard(emphasis)
        }
    }

    private var amountFont: Font {
        if isMasthead { return MastheadFont.font(size: min(figureSize, 96)) }
        return emphasis == .featured ? AppTypography.display : AppTypography.metric
    }

    /// Done steps: green on a neutral card, navy on green (green-on-green would vanish).
    private func stepFill(_ index: Int) -> Color {
        if index <= currentStep { return isMasthead ? AppColors.textOnPrimary : AppColors.primaryFill }
        return isMasthead ? AppColors.textOnPrimary.opacity(0.15) : AppColors.hairline
    }

    private var stepper: some View {
        HStack(alignment: .top, spacing: AppSpacing.xxs) {
            ForEach(Self.steps.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Capsule()
                        .fill(stepFill(index))
                        .frame(height: 6)
                    Text(Self.steps[index])
                        .font(AppTypography.caption)
                        .foregroundStyle(index == currentStep ? AppColors.text(onBrand: isMasthead)
                                                              : AppColors.secondaryText(onBrand: isMasthead))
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

    /// The closure record is Home's masthead (§20D): it outranks any new-loan offer below it.
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack {
                Kicker(text: loan.productName)
                Spacer()
                StatusBadge(loan.status)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Зээл бүрэн төлөгдөж хаагдлаа")
                    .font(AppTypography.heroTitle)
                    .foregroundStyle(AppColors.textOnPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Гэрээ \(loan.contractNumber) · \(MoneyFormat.amount(loan.principal, hidden: hideBalances))")
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textOnPrimaryMuted)
                    .monospacedDigit()
            }
            BentoRow {
                AppButton(title: "Гэрээ", systemImage: "doc.text", variant: .secondary, action: onContract)
                AppButton(title: "Түүх", systemImage: "clock.arrow.circlepath", variant: .secondary, action: onHistory)
            }
        }
        .mastheadCard()
    }
}

// MARK: - Shared

/// Recent activity as a flat editorial table on the page background: rules, no box.
/// The section heading ("02  Сүүлийн гүйлгээ · Бүгд →") is drawn by the screen.
struct RecentActivityCard: View {
    let items: [ActivityItem]
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                row(item)
                if item.id != items.last?.id { Divider().overlay(AppColors.hairline) }
            }
        }
    }

    /// Title, then "2026.11.17 · Амжилттай" — date and outcome on one line, amount on the right.
    private func row(_ item: ActivityItem) -> some View {
        let badge = item.status.badge
        let isIncoming = item.amount > 0
        return HStack(alignment: .center, spacing: AppSpacing.md) {
            Image(systemName: isIncoming ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size: AppIconSize.sm, weight: .bold))
                .foregroundStyle(isIncoming ? AppColors.textOnPrimary : AppColors.textPrimary)
                .frame(width: 36, height: 36)
                .background(isIncoming ? AppColors.primaryFill : AppColors.surface, in: Circle())
                .overlay(Circle().strokeBorder(AppColors.hairline, lineWidth: isIncoming ? 0 : 1))
                .accessibilityHidden(true)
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
            AmountView(value: item.amount, font: AppTypography.body.weight(.heavy).italic(), signed: true)
                .fixedSize()
        }
        .padding(.vertical, AppSpacing.sm)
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
