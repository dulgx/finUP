import Foundation
import Observation
import UserNotifications

/// System notification permission, reduced to what the inbox needs (FR-169).
enum NotificationPermission: Sendable, Equatable {
    /// Not checked yet — no prompt card is shown.
    case unknown
    case notDetermined
    case denied
    case authorized

    /// The in-app prompt card appears only when push can still be turned on.
    var needsPrompt: Bool { self == .notDetermined || self == .denied }
}

/// Wraps `UNUserNotificationCenter` so the view model is testable and nothing touches the
/// system prompt until the customer taps "Асаах" (never in init, FR-169: "appropriate context").
struct NotificationPermissionClient: Sendable {
    var status: @Sendable () async -> NotificationPermission
    var request: @Sendable () async -> Bool

    static let system = NotificationPermissionClient(
        status: {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            switch settings.authorizationStatus {
            case .notDetermined: return .notDetermined
            case .denied: return .denied
            case .authorized, .provisional, .ephemeral: return .authorized
            @unknown default: return .unknown
            }
        },
        request: {
            (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        })

    /// Previews and tests.
    static func fixed(_ permission: NotificationPermission) -> NotificationPermissionClient {
        NotificationPermissionClient(status: { permission }, request: { permission == .authorized })
    }
}

@MainActor
@Observable
final class NotificationsViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var notifications: [AppNotification] = []
    private(set) var permission: NotificationPermission = .unknown
    private(set) var isRetrying = false
    private(set) var isMarkingAll = false
    /// Non-blocking failure of a user action, shown as an alert.
    var actionError: RepositoryError?

    private let repository: any NotificationRepository
    private let permissionClient: NotificationPermissionClient
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    init(repository: any NotificationRepository,
         permissionClient: NotificationPermissionClient = .system,
         calendar: Calendar = .current,
         now: @escaping @Sendable () -> Date = { .now }) {
        self.repository = repository
        self.permissionClient = permissionClient
        self.calendar = calendar
        self.now = now
    }

    var groups: [NotificationGroup] { NotificationInbox.groups(notifications, now: now(), calendar: calendar) }
    var unreadCount: Int { NotificationInbox.unreadCount(notifications) }
    var isLoaded: Bool { phase == .loaded }

    // MARK: Loading

    func load() async {
        if phase == .loaded { return }
        phase = .loading
        await fetch()
    }

    /// Pull-to-refresh keeps the current list on failure (FR-195).
    func refresh() async { await fetch() }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    private func fetch() async {
        do {
            notifications = try await repository.loadNotifications()
            phase = .loaded
        } catch is CancellationError {
            // View went away mid-load.
        } catch {
            if phase == .loaded { return }
            phase = .failed(error as? RepositoryError ?? Self.unknownError)
        }
    }

    // MARK: Read state (FR-167)

    /// Marks one notification read. Optimistic; reverts if the server rejects it.
    func markRead(_ id: AppNotification.ID) async {
        guard let item = notifications.first(where: { $0.id == id }), !item.isRead else { return }
        notifications = NotificationInbox.marking(id, read: true, in: notifications)
        do {
            try await repository.markRead(ids: [id])
        } catch {
            notifications = NotificationInbox.marking(id, read: false, in: notifications)
        }
    }

    func markAllRead() async {
        guard unreadCount > 0, !isMarkingAll else { return }
        let previous = notifications
        isMarkingAll = true
        defer { isMarkingAll = false }
        notifications = NotificationInbox.markingAllRead(notifications)
        do {
            try await repository.markAllRead()
        } catch {
            notifications = previous
            actionError = error as? RepositoryError ?? Self.unknownError
        }
    }

    // MARK: Permission (FR-169)

    func refreshPermission() async {
        permission = await permissionClient.status()
    }

    /// Shows the system prompt. Only call when `permission == .notDetermined`;
    /// a denied permission can only be changed in Settings.
    func requestPermission() async {
        guard permission == .notDetermined else { return }
        _ = await permissionClient.request()
        permission = await permissionClient.status()
    }

    static let unknownError = RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN")
}
