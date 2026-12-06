import Foundation

// In-app notifications. Spec: docs/functional-requirements.md §7.19, design-system.md §7 (Module: Notifications)

enum NotificationCategory: String, ForwardCompatibleStatus {
    case paymentReminder = "payment_reminder"
    case applicationStatus = "application_status"
    case disbursement
    case system
    case unknown
}

/// Where tapping a notification should take the customer (FR-168).
/// Emitted by `NotificationsView`; the app shell owns the actual navigation.
enum NotificationRoute: Hashable, Sendable {
    case loan(id: String)
    case repayment(loanID: String)
    case application(id: String)
    case transaction(id: String)
    case supportRequest(reference: String)
    case support
}

struct AppNotification: Identifiable, Hashable, Sendable {
    let id: String
    let category: NotificationCategory
    let title: String
    let body: String
    let date: Date
    var isRead: Bool
    /// Optional amount mentioned in the notification; rendered through discreet mode.
    var amount: Decimal?
    var route: NotificationRoute?
}

// MARK: - Inbox logic (pure, unit-tested)

struct NotificationGroup: Identifiable, Hashable, Sendable {
    enum Period: Int, CaseIterable, Sendable {
        case today, yesterday, earlier

        var title: String {
            switch self {
            case .today:     "Өнөөдөр"
            case .yesterday: "Өчигдөр"
            case .earlier:   "Өмнөх"
            }
        }
    }

    let period: Period
    let items: [AppNotification]

    var id: Period { period }
}

enum NotificationInbox {
    /// Newest first, bucketed into Өнөөдөр / Өчигдөр / Өмнөх. Empty buckets are omitted.
    /// Notifications dated in the future (clock skew) count as today.
    static func groups(_ notifications: [AppNotification], now: Date,
                       calendar: Calendar = .current) -> [NotificationGroup] {
        let startOfToday = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday

        let sorted = notifications.sorted { ($0.date, $0.id) > ($1.date, $1.id) }
        let buckets = Dictionary(grouping: sorted) { item -> NotificationGroup.Period in
            if item.date >= startOfToday { return .today }
            if item.date >= startOfYesterday { return .yesterday }
            return .earlier
        }
        return NotificationGroup.Period.allCases.compactMap { period in
            guard let items = buckets[period], !items.isEmpty else { return nil }
            return NotificationGroup(period: period, items: items)
        }
    }

    static func unreadCount(_ notifications: [AppNotification]) -> Int {
        notifications.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
    }

    static func markingAllRead(_ notifications: [AppNotification]) -> [AppNotification] {
        notifications.map { var copy = $0; copy.isRead = true; return copy }
    }

    static func marking(_ id: AppNotification.ID, read: Bool,
                        in notifications: [AppNotification]) -> [AppNotification] {
        notifications.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.isRead = read
            return copy
        }
    }
}
