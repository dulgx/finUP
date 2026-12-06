import SwiftUI
import UIKit

/// Мэдэгдэл tab — in-app inbox (FR-162 … FR-170, design-system.md §7 Module: Notifications).
///
/// Navigation for a tapped notification is owned by the app shell: the view only emits a
/// `NotificationRoute` through `onRoute` (FR-168).
struct NotificationsView: View {
    @State private var viewModel: NotificationsViewModel
    @State private var promptDismissed = false
    private let onRoute: (NotificationRoute) -> Void
    private let onUnreadCountChange: ((Int) -> Void)?

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    init(repository: any NotificationRepository,
         onRoute: @escaping (NotificationRoute) -> Void,
         onUnreadCountChange: ((Int) -> Void)? = nil) {
        self.init(viewModel: NotificationsViewModel(repository: repository),
                  onRoute: onRoute, onUnreadCountChange: onUnreadCountChange)
    }

    /// Previews and tests inject a view model with a fixed permission client.
    init(viewModel: NotificationsViewModel,
         onRoute: @escaping (NotificationRoute) -> Void,
         onUnreadCountChange: ((Int) -> Void)? = nil) {
        _viewModel = State(initialValue: viewModel)
        self.onRoute = onRoute
        self.onUnreadCountChange = onUnreadCountChange
    }

    var body: some View {
        NavigationStack {
            content
                .background(AppColors.background)
                .navigationTitle("Мэдэгдэл")
                .toolbar { toolbar }
                .task {
                    await viewModel.refreshPermission()
                    await viewModel.load()
                }
                .onChange(of: viewModel.unreadCount, initial: true) { _, count in
                    onUnreadCountChange?(count)
                }
                .onChange(of: scenePhase) { _, phase in
                    // Customer may have changed the permission in Settings.
                    if phase == .active { Task { await viewModel.refreshPermission() } }
                }
                .alert("Алдаа гарлаа", isPresented: actionErrorBinding, presenting: viewModel.actionError) { _ in
                    Button("Ойлголоо", role: .cancel) {}
                } message: { error in
                    Text("\(error.message)\nЛавлах код: \(error.reference)")
                }
        }
    }

    // MARK: Phases

    @ViewBuilder private var content: some View {
        switch viewModel.phase {
        case .loading:
            List {
                ForEach(NotificationsView.placeholders) { NotificationRow(notification: $0) }
                    .listRowBackground(AppColors.surface)
            }
            .scrollContentBackground(.hidden)
            .skeleton(true)

        case .failed(let error):
            ScrollView {
                ErrorStateView(message: error.message, reference: error.reference,
                               isRetrying: viewModel.isRetrying) {
                    Task { await viewModel.retry() }
                }
                .bentoCard()
                .padding(AppSpacing.screenMargin)
            }

        case .loaded:
            List {
                if showsPermissionPrompt {
                    Section {
                        permissionCard
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                if viewModel.notifications.isEmpty {
                    Section {
                        EmptyStateView(systemImage: "bell.slash", title: "Мэдэгдэл алга",
                                       message: "Төлөлтийн сануулга, хүсэлтийн төлөв болон бусад мэдэгдэл энд ирнэ.")
                            .listRowBackground(AppColors.surface)
                    }
                }
                ForEach(viewModel.groups) { group in
                    Section {
                        ForEach(group.items) { item in
                            row(item)
                        }
                    } header: {
                        Text(group.period.title)
                            .font(AppTypography.supporting.weight(.semibold))
                            .foregroundStyle(AppColors.textSecondary)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .refreshable { await viewModel.refresh() }
        }
    }

    private func row(_ item: AppNotification) -> some View {
        Button {
            if let route = item.route { onRoute(route) }
            Task { await viewModel.markRead(item.id) }
        } label: {
            NotificationRow(notification: item, now: .now)
        }
        .buttonStyle(.plain)
        .listRowBackground(AppColors.surface)
        .accessibilityHint(item.route == nil ? "" : "Дэлгэрэнгүйг нээнэ")
        .swipeActions(edge: .leading) {
            if !item.isRead {
                Button("Уншсан", systemImage: "envelope.open") {
                    Task { await viewModel.markRead(item.id) }
                }
                .tint(AppColors.info.fill)
            }
        }
    }

    // MARK: Permission prompt (FR-169)

    private var showsPermissionPrompt: Bool {
        viewModel.permission.needsPrompt && !promptDismissed
    }

    private var permissionCard: some View {
        let denied = viewModel.permission == .denied
        return VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: AppIconSize.lg, weight: .semibold))
                    .foregroundStyle(AppColors.info.text)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text("Мэдэгдэл асаах")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(AppColors.textPrimary)
                    Text(denied
                         ? "Мэдэгдэл унтарсан байна. Төлөлтийн сануулга авахын тулд Тохиргооноос асаана уу."
                         : "Төлөлтийн сануулга, хүсэлтийн төлөвийг цаг алдалгүй мэдээрэй. Түгжээтэй дэлгэц дээр дүн харагдахгүй.")
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            BentoRow {
                AppButton(title: denied ? "Тохиргоо нээх" : "Асаах") {
                    if denied {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    } else {
                        Task { await viewModel.requestPermission() }
                    }
                }
                AppButton(title: "Дараа", variant: .tertiary) { promptDismissed = true }
            }
        }
        .bentoCard(background: AppColors.info.tint)
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                Task { await viewModel.markAllRead() }
            } label: {
                Label("Бүгдийг уншсан", systemImage: "checkmark.circle")
            }
            .disabled(!viewModel.isLoaded || viewModel.unreadCount == 0 || viewModel.isMarkingAll)
            .accessibilityLabel("Бүгдийг уншсанаар тэмдэглэх")
        }
    }

    private var actionErrorBinding: Binding<Bool> {
        Binding(get: { viewModel.actionError != nil }, set: { if !$0 { viewModel.actionError = nil } })
    }

    fileprivate static let placeholders: [AppNotification] = (0..<5).map {
        AppNotification(id: "placeholder-\($0)", category: .system, title: "Мэдэгдлийн гарчиг",
                        body: "Мэдэгдлийн дэлгэрэнгүй текст энд харагдана.", date: .now, isRead: true)
    }
}

// MARK: - Row

/// One inbox row: category icon, title, body, optional amount, time, unread marker.
/// Unread is shown by a dot **and** a semibold title, and read out by VoiceOver (not color alone).
struct NotificationRow: View {
    let notification: AppNotification
    var now: Date = .now

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            let tone = notification.category.tone.colors
            Image(systemName: notification.category.systemImage)
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(tone.text)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .background(tone.tint, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(notification.category.title)
                        .font(AppTypography.caption.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                    Spacer(minLength: AppSpacing.xs)
                    Text(AsOfLabel.format(notification.date, now: now))
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        .monospacedDigit()
                }
                Text(notification.title)
                    .font(notification.isRead ? AppTypography.body : AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                Text(notification.body)
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(3)
                if let amount = notification.amount {
                    Text(MoneyFormat.amount(amount, hidden: hideBalances))
                        .financialFont(AppTypography.supporting.weight(.semibold))
                        .foregroundStyle(AppColors.textPrimary)
                }
            }

            Circle()
                .fill(AppColors.primaryText)
                .frame(width: 8, height: 8)
                .padding(.top, AppSpacing.xs)
                .opacity(notification.isRead ? 0 : 1)
                .accessibilityHidden(true)
        }
        .padding(.vertical, AppSpacing.xxs)
        .frame(minHeight: AppHitTarget.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts: [String] = []
        if !notification.isRead { parts.append("Уншаагүй") }
        parts.append(notification.category.title)
        parts.append(notification.title)
        parts.append(notification.body)
        if let amount = notification.amount { parts.append(MoneyFormat.spoken(amount, hidden: hideBalances)) }
        parts.append(AsOfLabel.format(notification.date, now: now))
        return parts.joined(separator: ". ")
    }
}

extension NotificationCategory {
    var title: String {
        switch self {
        case .paymentReminder:   "Төлбөр"
        case .applicationStatus: "Зээлийн хүсэлт"
        case .disbursement:      "Олголт"
        case .system:            "Мэдээлэл"
        case .unknown:           "Бусад"
        }
    }

    var systemImage: String {
        switch self {
        case .paymentReminder:   "calendar.badge.clock"
        case .applicationStatus: "doc.text.magnifyingglass"
        case .disbursement:      "arrow.down.circle"
        case .system:            "info.circle"
        case .unknown:           "bell"
        }
    }

    var tone: StatusTone {
        switch self {
        case .paymentReminder:   .warning
        case .applicationStatus: .info
        case .disbursement:      .success
        case .system, .unknown:  .neutral
        }
    }
}

#Preview("Inbox") {
    NotificationsView(viewModel: NotificationsViewModel(
        repository: MockNotificationRepository(latency: .zero),
        permissionClient: .fixed(.notDetermined)), onRoute: { print($0) })
}
#Preview("Empty") {
    NotificationsView(viewModel: NotificationsViewModel(
        repository: MockNotificationRepository(outcome: .empty, latency: .zero),
        permissionClient: .fixed(.authorized)), onRoute: { _ in })
}
#Preview("Error") {
    NotificationsView(viewModel: NotificationsViewModel(
        repository: MockNotificationRepository(outcome: .failure, latency: .zero),
        permissionClient: .fixed(.authorized)), onRoute: { _ in })
}
#Preview("Dark") {
    NotificationsView(viewModel: NotificationsViewModel(
        repository: MockNotificationRepository(latency: .zero),
        permissionClient: .fixed(.denied)), onRoute: { _ in })
        .preferredColorScheme(.dark)
}
