import SwiftUI

/// Loan details + repayment schedule (FR-126, FR-127, FR-128, FR-129).
struct LoanDetailView: View {
    let loan: Loan
    var now: Date = .now
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                summary
                if let overdue = loan.overdue {
                    overdueNotice(overdue)
                }
                terms
                if loan.status != .closed {
                    RepaymentProgressCard(loan: loan)
                }
                Text("Төлөлтийн хуваарь")
                    .font(AppTypography.sectionTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .padding(.top, AppSpacing.sm)
                    .accessibilityAddTraits(.isHeader)
                InstallmentTimeline(installments: loan.schedule, now: now)
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle(loan.productName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { DiscreetModeToggle() }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                BentoCardHeader(title: "Үлдэгдэл")
                Spacer()
                StatusBadge(loan.status)
            }
            AmountView(value: loan.outstanding, font: AppTypography.display)
            AsOfLabel(date: loan.asOf)
        }
        .bentoCard(.featured)
    }

    private func overdueNotice(_ overdue: OverdueInfo) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AppColors.danger.text)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text("\(MoneyFormat.amount(overdue.amount, hidden: hideBalances)) · \(overdue.daysOverdue) хоног хэтэрсэн")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(AppColors.danger.text)
                    .monospacedDigit()
                Text("Хугацаа хэтэрсэн төлөлтөө аль болох хурдан төлнө үү.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textPrimary)
            }
        }
        .bentoCard(background: AppColors.danger.tint)
        .accessibilityElement(children: .combine)
    }

    private var terms: some View {
        VStack(spacing: AppSpacing.cardGap) {
            BentoRow {
                term("Зээлийн дүн", MoneyFormat.amount(loan.principal, hidden: hideBalances))
                term("Хүү", "Сарын \(loan.monthlyRatePercent.formatted())%")
            }
            BentoRow {
                term("Хугацаа", "\(loan.termMonths) сар")
                term("Гэрээ", loan.contractNumber)
            }
        }
    }

    private func term(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            BentoCardHeader(title: label)
            Text(value)
                .financialFont(AppTypography.cardTitle)
                .foregroundStyle(AppColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .bentoCard()
        .accessibilityElement(children: .combine)
    }
}

/// Every installment with amount, date, principal/interest split, and status.
/// Paid, due, overdue, and upcoming are distinguishable by label + icon, not color alone (FR-128).
struct InstallmentTimeline: View {
    let installments: [Installment]
    var now: Date = .now
    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(installments) { item in
                row(item)
                if item.id != installments.last?.id {
                    Divider().overlay(AppColors.hairline).padding(.leading, 40)
                }
            }
        }
        .bentoCard()
    }

    private func row(_ item: Installment) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            Text("\(item.number)")
                .financialFont(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(item.status == .paid ? AppColors.textSecondary : AppColors.textPrimary)
                .frame(width: 28, height: 28)
                .background(item.status == .paid ? AppColors.hairline : AppColors.primarySoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(DueCountdown.dateText(item.dueDate))
                        .font(AppTypography.body.weight(.semibold))
                        .foregroundStyle(AppColors.textPrimary)
                    Spacer()
                    AmountView(value: item.amount, font: AppTypography.body.weight(.semibold))
                        .fixedSize()
                }
                Text("Үндсэн \(MoneyFormat.amount(item.principal, hidden: hideBalances)) · Хүү \(MoneyFormat.amount(item.interest, hidden: hideBalances))")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
                StatusBadge(status: item.status.badge)
            }
        }
        .padding(.vertical, AppSpacing.sm)
        .opacity(item.status == .paid ? 0.75 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.number)-р төлөлт, \(DueCountdown.dateText(item.dueDate)), "
                            + "\(MoneyFormat.spoken(item.amount, hidden: hideBalances)), \(item.status.badge.label)")
    }
}

extension Installment.Status {
    var badge: BadgeStatus {
        switch self {
        case .paid:     .init(label: "Төлөгдсөн", systemImage: "checkmark.circle.fill", tone: .success)
        case .due:      .init(label: "Төлөх", systemImage: "clock.fill", tone: .warning)
        case .overdue:  .init(label: "Хугацаа хэтэрсэн", systemImage: "exclamationmark.triangle.fill", tone: .danger)
        case .upcoming: .init(label: "Удахгүй", systemImage: "calendar", tone: .neutral)
        }
    }
}

#Preview {
    NavigationStack {
        LoanDetailView(loan: try! MockDashboardRepository(scenario: .activeLoan).snapshot().loans[0])
    }
}
