import Foundation

/// Customer situations the mock backend can return. Used in DEBUG builds and tests
/// to review every Home state (design-system.md §7, Part II §20 A–D).
enum MockScenario: String, CaseIterable, Identifiable, Sendable {
    case newCustomer
    case applicationPending
    case activeLoan
    case overdue
    case completed
    case failure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newCustomer:        "Шинэ хэрэглэгч"
        case .applicationPending: "Хүсэлт хүлээгдэж буй"
        case .activeLoan:         "Идэвхтэй зээл"
        case .overdue:            "Хугацаа хэтэрсэн"
        case .completed:          "Зээл хаагдсан"
        case .failure:            "Сервер алдаа"
        }
    }
}

/// In-memory stand-in for the lender API. Values are illustrative; the real schedule,
/// rates, and balances always come from the loan management system (FR-050, BR-006).
struct MockDashboardRepository: DashboardRepository {
    var scenario: MockScenario
    var latency: Duration = .milliseconds(600)
    var now: Date = .now
    var calendar: Calendar = .current

    func loadDashboard() async throws -> DashboardSnapshot {
        try await Task.sleep(for: latency)
        return try snapshot()
    }

    /// Synchronous builder, used directly by tests.
    func snapshot() throws -> DashboardSnapshot {
        let products = Self.products
        switch scenario {
        case .newCustomer:
            return DashboardSnapshot(
                customerFirstName: "Бат", loans: [], application: nil,
                eligibility: Eligibility(indicativeLimit: 5_000_000,
                                         explanation: "Таны орлогын мэдээлэлд үндэслэсэн урьдчилсан дүн. Эцсийн шийдвэр биш."),
                products: products, recentActivity: [], asOf: now)

        case .applicationPending:
            return DashboardSnapshot(
                customerFirstName: "Бат", loans: [],
                application: ApplicationSummary(
                    id: "app-1", reference: "SND-2026-004812", productName: "Хэрэглээний зээл",
                    requestedAmount: 3_000_000, termMonths: 12, status: .underReview,
                    updatedAt: now.addingTimeInterval(-3_600 * 3),
                    nextStep: "Бид таны хүсэлтийг шалгаж байна. Ихэвчлэн 1 ажлын өдөр шаардагдана."),
                eligibility: Eligibility(indicativeLimit: 5_000_000, explanation: ""),
                products: products, recentActivity: [], asOf: now)

        case .activeLoan:
            let loan = makeLoan(paidCount: 4, overdueCount: 0)
            return DashboardSnapshot(
                customerFirstName: "Бат", loans: [loan], application: nil, eligibility: nil,
                products: products, recentActivity: activity(for: loan), asOf: now)

        case .overdue:
            let loan = makeLoan(paidCount: 3, overdueCount: 1)
            return DashboardSnapshot(
                customerFirstName: "Бат", loans: [loan], application: nil, eligibility: nil,
                products: products, recentActivity: activity(for: loan), asOf: now)

        case .completed:
            let loan = makeLoan(paidCount: 12, overdueCount: 0)
            return DashboardSnapshot(
                customerFirstName: "Бат", loans: [loan], application: nil,
                eligibility: Eligibility(indicativeLimit: 8_000_000, explanation: ""),
                products: products, recentActivity: activity(for: loan), asOf: now)

        case .failure:
            throw RepositoryError(message: "Мэдээллийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
                                  reference: "SND-7F3A-21C9")
        }
    }

    // MARK: - Builders

    static let products: [LoanProduct] = [
        LoanProduct(id: "consumer", name: "Хэрэглээний зээл", tagline: "Өдөр тутмын хэрэгцээнд",
                    minAmount: 500_000, maxAmount: 10_000_000, maxTermMonths: 24, monthlyRateFromPercent: 2.4,
                    requirements: ["18 нас хүрсэн Монгол Улсын иргэн", "Тогтмол орлоготой",
                                   "Зээлийн мэдээллийн санд хугацаа хэтэрсэн зээлгүй"]),
        LoanProduct(id: "salary", name: "Цалингийн зээл", tagline: "Цалингаа барьцаалан",
                    minAmount: 300_000, maxAmount: 20_000_000, maxTermMonths: 36, monthlyRateFromPercent: 1.9,
                    requirements: ["Нийгмийн даатгалын шимтгэлээ сүүлийн 6 сар төлсөн",
                                   "Цалингаа банкаар авдаг", "Хугацаа хэтэрсэн зээлгүй"]),
    ]

    /// 12-month, 10,000,000 ₮ loan with equal principal installments.
    private func makeLoan(paidCount: Int, overdueCount: Int) -> Loan {
        let principal: Decimal = 10_000_000
        let term = 12
        let rate: Decimal = 2.4
        let monthlyPrincipal = round(principal / Decimal(term))
        let firstDue = calendar.date(byAdding: .day, value: 9 - 30 * paidCount - 30 * overdueCount, to: now)!

        var remaining = principal
        var schedule: [Installment] = []
        for i in 0..<term {
            let interest = round(remaining * rate / 100)
            let principalPart = i == term - 1 ? remaining : monthlyPrincipal
            let status: Installment.Status =
                i < paidCount ? .paid
                : i < paidCount + overdueCount ? .overdue
                : i == paidCount + overdueCount ? .due
                : .upcoming
            schedule.append(Installment(
                id: "inst-\(i + 1)", number: i + 1,
                dueDate: calendar.date(byAdding: .month, value: i, to: firstDue)!,
                amount: principalPart + interest, principal: principalPart, interest: interest,
                status: paidCount >= term ? .paid : status))
            remaining -= principalPart
        }

        let paidPrincipal = schedule.filter { $0.status == .paid }.reduce(Decimal(0)) { $0 + $1.principal }
        let overdueAmount = schedule.filter { $0.status == .overdue }.reduce(Decimal(0)) { $0 + $1.amount }
        let closed = paidCount >= term

        return Loan(
            id: "loan-1", productName: "Хэрэглээний зээл", contractNumber: "ЗГ-2026/0731",
            principal: principal, outstanding: principal - paidPrincipal, paidPrincipal: paidPrincipal,
            monthlyRatePercent: rate, termMonths: term,
            disbursedAt: calendar.date(byAdding: .month, value: -1, to: firstDue)!,
            status: closed ? .closed : overdueCount > 0 ? .overdue : .active,
            schedule: schedule,
            overdue: overdueCount > 0 ? OverdueInfo(amount: overdueAmount, daysOverdue: 21, confirmedCharges: nil) : nil,
            asOf: now.addingTimeInterval(-120))
    }

    private func activity(for loan: Loan) -> [ActivityItem] {
        let paid = loan.schedule.filter { $0.status == .paid }.suffix(2).reversed()
        var items = paid.map {
            ActivityItem(id: "pay-\($0.number)", kind: .repayment, title: "Төлөлт · \($0.number)-р сар",
                         amount: -$0.amount, date: $0.dueDate, status: .succeeded)
        }
        items.append(ActivityItem(id: "disb-1", kind: .disbursement, title: "Зээл олгосон",
                                  amount: loan.principal, date: loan.disbursedAt, status: .succeeded))
        return items
    }

    private func round(_ value: Decimal) -> Decimal {
        var input = value, result = Decimal()
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }
}
