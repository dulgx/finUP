import Foundation

/// In-app notification inbox (FR §13: Notifications). Failures are `RepositoryError`.
protocol NotificationRepository: Sendable {
    func loadNotifications() async throws -> [AppNotification]
    func markRead(ids: [AppNotification.ID]) async throws
    func markAllRead() async throws
}
