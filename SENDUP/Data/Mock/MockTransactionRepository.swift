import Foundation

/// Transaction history situations the mock backend can return.
enum MockTransactionScenario: String, CaseIterable, Identifiable, Sendable {
    case populated
    case empty
    case failure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .populated: "Гүйлгээтэй"
        case .empty:     "Гүйлгээгүй"
        case .failure:   "Сервер алдаа"
        }
    }
}

/// In-memory stand-in for the transactions API. Values are illustrative.
struct MockTransactionRepository: TransactionRepository {
    var scenario: MockTransactionScenario = .populated
    var latency: Duration = .milliseconds(600)
    var now: Date = .now
    var calendar: Calendar = .current

    func transactions() async throws -> [Transaction] {
        try await Task.sleep(for: latency)
        return try list()
    }

    /// Synchronous builder, used directly by tests and previews.
    func list() throws -> [Transaction] {
        switch scenario {
        case .empty:
            return []
        case .failure:
            throw RepositoryError(message: "Гүйлгээний түүхийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
                                  reference: "SND-TXN-5B02")
        case .populated:
            return populated()
        }
    }

    private func populated() -> [Transaction] {
        let contract = "ЗГ-2026/0731"
        func daysAgo(_ days: Int, hour: Int = 10, minute: Int = 15) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))!
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }
        func tx(_ id: String, _ kind: Transaction.Kind, _ title: String, _ amount: Decimal, _ date: Date,
                _ status: PaymentStatus = .succeeded, method: String? = nil) -> Transaction {
            Transaction(id: id, kind: kind, title: title, amount: amount, date: date, status: status,
                        reference: "TXN-\(id.uppercased())", loanContractNumber: contract, methodTitle: method)
        }
        return [
            tx("p6", .repayment, "Төлөлт · 5-р сар", -1_066_667, daysAgo(0, hour: 9, minute: 41), .processing,
               method: "Банкны апп (QPay)"),
            tx("p5f", .repayment, "Төлөлт · 5-р сар", -1_066_667, daysAgo(1, hour: 21, minute: 8), .failed,
               method: "Банкны апп (QPay)"),
            tx("p4", .repayment, "Төлөлт · 4-р сар", -1_086_667, daysAgo(31), method: "Дансаар шилжүүлэх"),
            tx("f2", .fee, "Хугацаа хэтрүүлсний хүү", -12_400, daysAgo(35)),
            tx("p3", .repayment, "Төлөлт · 3-р сар", -1_106_667, daysAgo(62), method: "Банкны апп (QPay)"),
            tx("r1", .refund, "Илүү төлөлтийн буцаалт", 20_000, daysAgo(64)),
            tx("p2", .repayment, "Төлөлт · 2-р сар", -1_126_667, daysAgo(92), method: "Банкны апп (QPay)"),
            tx("p1", .repayment, "Төлөлт · 1-р сар", -1_146_667, daysAgo(122), method: "Дансаар шилжүүлэх"),
            tx("f1", .fee, "Зээлийн үйлчилгээний шимтгэл", -50_000, daysAgo(152, hour: 14, minute: 2)),
            tx("d1", .disbursement, "Зээл олгосон", 10_000_000, daysAgo(152, hour: 14, minute: 0)),
        ]
    }
}
