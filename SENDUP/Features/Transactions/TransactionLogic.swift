import Foundation

// Pure transaction-history logic — unit-tested in SENDUPTests/RepaymentTests.swift.

/// Type filter (FR-157).
enum TransactionFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case all, payments, disbursements, fees

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:           "Бүгд"
        case .payments:      "Төлөлт"
        case .disbursements: "Олголт"
        case .fees:          "Шимтгэл"
        }
    }

    func matches(_ transaction: Transaction) -> Bool {
        switch self {
        case .all:           true
        // Refunds are money returned against payments, so they live with payments.
        case .payments:      transaction.kind == .repayment || transaction.kind == .refund
        case .disbursements: transaction.kind == .disbursement
        case .fees:          transaction.kind == .fee
        }
    }

    /// Empty-state copy that explains *why* the list is empty (FR-191).
    var emptyMessage: String {
        switch self {
        case .all:           "Зээл авах эсвэл төлөлт хийхэд гүйлгээ энд харагдана."
        case .payments:      "Төлөлт хийгдээгүй байна."
        case .disbursements: "Зээл олголт хийгдээгүй байна."
        case .fees:          "Шимтгэл төлөөгүй байна."
        }
    }
}

/// One month of transactions, newest first.
struct TransactionMonth: Identifiable, Hashable, Sendable {
    let year: Int
    let month: Int
    let transactions: [Transaction]

    var id: String { "\(year)-\(month)" }

    /// "2026 оны 12-р сар" — from components; `mn_MN` renders months as Roman numerals.
    var title: String { "\(year) оны \(month)-р сар" }

    /// What the customer paid this month: outgoing transactions the backend marked succeeded.
    /// Pending, failed and reversed payments never count (FR-141).
    var confirmedPaidOut: Decimal {
        transactions.filter { $0.status.isConfirmedPaid && $0.amount < 0 }
            .reduce(Decimal(0)) { $0 + $1.amount.magnitude }
    }

    /// Transactions still waiting on a final status.
    var unsettledCount: Int {
        transactions.filter { [.created, .pending, .processing].contains($0.status) }.count
    }
}

enum TransactionGrouping {
    /// The most recent month with a confirmed payment, so the masthead never leads with a bare 0 ₮
    /// while a payment is only pending. Falls back to the latest month. The label names the month.
    static func summaryMonth(_ months: [TransactionMonth]) -> TransactionMonth? {
        months.first { $0.confirmedPaidOut > 0 } ?? months.first
    }

    /// "12-р сарын 6, 09:41" — the row date under a month heading, so the year is not repeated.
    static func rowDate(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        return String(format: "%d-р сарын %d, %02d:%02d", c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    /// Filters, then groups by calendar month. Months newest first; transactions newest first within a month.
    static func months(_ transactions: [Transaction], filter: TransactionFilter = .all,
                       calendar: Calendar = .current) -> [TransactionMonth] {
        let sorted = transactions.filter(filter.matches).sorted { lhs, rhs in
            lhs.date != rhs.date ? lhs.date > rhs.date : lhs.id < rhs.id
        }
        var result: [TransactionMonth] = []
        var current: (year: Int, month: Int, items: [Transaction])?
        for tx in sorted {
            let c = calendar.dateComponents([.year, .month], from: tx.date)
            let year = c.year ?? 0, month = c.month ?? 0
            if let open = current, open.year == year, open.month == month {
                current?.items.append(tx)
            } else {
                if let open = current {
                    result.append(TransactionMonth(year: open.year, month: open.month, transactions: open.items))
                }
                current = (year, month, [tx])
            }
        }
        if let open = current {
            result.append(TransactionMonth(year: open.year, month: open.month, transactions: open.items))
        }
        return result
    }
}

extension Transaction.Kind {
    var title: String {
        switch self {
        case .repayment:    "Төлөлт"
        case .disbursement: "Зээл олголт"
        case .fee:          "Шимтгэл"
        case .refund:       "Буцаалт"
        }
    }

    var systemImage: String {
        switch self {
        case .repayment:    "arrow.up.right"
        case .disbursement: "arrow.down.left"
        case .fee:          "percent"
        case .refund:       "arrow.uturn.left"
        }
    }
}

extension Transaction {
    /// A receipt is offered only for backend-confirmed transactions (FR-140, FR-158).
    var hasReceipt: Bool { status.isConfirmedPaid }

    /// Plain-text receipt for sharing. Built only on an explicit customer action.
    func receiptText(calendar: Calendar = .current) -> String {
        var lines = [
            "FinUP — Гүйлгээний баримт",
            "Төрөл: \(kind.title)",
            "Гүйлгээ: \(title)",
            "Дүн: \(MoneyFormat.signed(amount))",
            "Огноо: \(RepaymentDateFormat.dateTime(date, calendar: calendar))",
            "Төлөв: \(status.badge.label)",
            "Лавлах дугаар: \(reference)",
            "Гэрээ: \(loanContractNumber)",
        ]
        if let methodTitle { lines.append("Төлбөрийн хэрэгсэл: \(methodTitle)") }
        return lines.joined(separator: "\n")
    }
}
