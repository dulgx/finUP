import Foundation

/// In-memory notification inbox. Read state persists for the lifetime of the instance.
actor MockNotificationRepository: NotificationRepository {
    private let outcome: MockFeatureOutcome
    private let latency: Duration
    private let failMutations: Bool
    private var items: [AppNotification]

    init(outcome: MockFeatureOutcome = .loaded, latency: Duration = .milliseconds(500),
         failMutations: Bool = false, now: Date = .now, calendar: Calendar = .current) {
        self.outcome = outcome
        self.latency = latency
        self.failMutations = failMutations
        self.items = outcome == .loaded ? Self.fixtures(now: now, calendar: calendar) : []
    }

    static let loadError = RepositoryError(
        message: "Мэдэгдлүүдийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
        reference: "SND-NTF-3B2D")
    static let mutationError = RepositoryError(
        message: "Төлөвийг шинэчилж чадсангүй.", reference: "SND-NTF-77A0")

    func loadNotifications() async throws -> [AppNotification] {
        try await Task.sleep(for: latency)
        if outcome == .failure { throw Self.loadError }
        return items
    }

    func markRead(ids: [AppNotification.ID]) async throws {
        try await Task.sleep(for: latency / 4)
        if failMutations { throw Self.mutationError }
        let set = Set(ids)
        for index in items.indices where set.contains(items[index].id) {
            items[index].isRead = true
        }
    }

    func markAllRead() async throws {
        try await Task.sleep(for: latency / 2)
        if failMutations { throw Self.mutationError }
        items = NotificationInbox.markingAllRead(items)
    }

    // MARK: Fixtures

    static func fixtures(now: Date, calendar: Calendar = .current) -> [AppNotification] {
        func ago(days: Int = 0, hours: Int = 0) -> Date {
            let shifted = calendar.date(byAdding: .day, value: -days, to: now) ?? now
            return shifted.addingTimeInterval(TimeInterval(-hours * 3_600))
        }
        let startOfToday = calendar.startOfDay(for: now)
        // Keep "today" items inside today even right after midnight.
        let earlyToday = max(startOfToday, now.addingTimeInterval(-1_800))

        return [
            AppNotification(id: "n-1", category: .paymentReminder, title: "Төлөлтийн сануулга",
                            body: "3 хоногийн дараа төлөх төлбөр байна. Хугацаандаа төлж, алданги үүсэхээс сэргийлээрэй.",
                            date: earlyToday, isRead: false, amount: 1_073_333,
                            route: .repayment(loanID: "loan-1")),
            AppNotification(id: "n-2", category: .applicationStatus, title: "Хүсэлтийн төлөв шинэчлэгдлээ",
                            body: "SND-2026-004812 дугаартай хүсэлтийг шалгаж эхэллээ.",
                            date: max(startOfToday, now.addingTimeInterval(-5_400)), isRead: false,
                            route: .application(id: "app-1")),
            AppNotification(id: "n-3", category: .disbursement, title: "Зээл олгогдлоо",
                            body: "Таны дансанд зээлийн мөнгө шилжлээ.",
                            date: ago(days: 1, hours: 2), isRead: true, amount: 10_000_000,
                            route: .loan(id: "loan-1")),
            AppNotification(id: "n-4", category: .paymentReminder, title: "Төлбөр амжилттай",
                            body: "Таны төлбөр хүлээн авагдлаа. Баримтыг гүйлгээний түүхээс харна уу.",
                            date: ago(days: 4), isRead: true, amount: 1_093_333,
                            route: .transaction(id: "pay-4")),
            AppNotification(id: "n-5", category: .system, title: "Шинэ хувилбар",
                            body: "Аппликейшний шинэ хувилбарт гүйлгээний хуулга татах боломж нэмэгдлээ.",
                            date: ago(days: 8), isRead: false),
            AppNotification(id: "n-6", category: .system, title: "Гомдлын хариу",
                            body: "GM-2026-000318 дугаартай хүсэлтэд хариу ирлээ.",
                            date: ago(days: 12), isRead: true,
                            route: .supportRequest(reference: "GM-2026-000318")),
        ]
    }
}
