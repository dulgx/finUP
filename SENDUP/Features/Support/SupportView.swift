import SwiftUI

/// Тусламж hub — FAQ, contact, complaint form, and request status (FR §7.21).
/// No own `NavigationStack`: push it from Profile or a Home shortcut.
struct SupportView: View {
    private let repository: any SupportRepository
    @State private var tickets: SupportLoader<[SupportTicket]>
    @State private var showsComplaintForm = false

    init(repository: any SupportRepository) {
        self.repository = repository
        _tickets = State(initialValue: SupportLoader { try await repository.loadTickets() })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                BentoRow {
                    NavigationLink { FAQView(repository: repository) } label: {
                        SupportTile(title: "Түгээмэл асуулт", systemImage: "questionmark.circle")
                    }
                    .buttonStyle(.plain)
                    NavigationLink { ContactView(repository: repository) } label: {
                        SupportTile(title: "Холбоо барих", systemImage: "phone")
                    }
                    .buttonStyle(.plain)
                }

                complaintCard

                SupportSectionTitle(text: "Миний хүсэлтүүд")
                ticketList
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(AppColors.background)
        .navigationTitle("Тусламж")
        .navigationBarTitleDisplayMode(.large)
        .task { await tickets.load() }
        .refreshable { await tickets.refresh() }
        .sheet(isPresented: $showsComplaintForm) {
            ComplaintFormView(repository: repository) { _ in
                Task { await tickets.refresh() }
            }
        }
    }

    private var complaintCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            BentoCardHeader(title: "Гомдол, хүсэлт", systemImage: "bubble.left.and.exclamationmark.bubble.right")
            Text("Асуудал гарсан уу? Бидэнд бичээрэй. Илгээсний дараа лавлах дугаар өгөх бөгөөд төлөвийг эндээс хянана.")
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            AppButton(title: "Гомдол, хүсэлт илгээх", systemImage: "square.and.pencil") {
                showsComplaintForm = true
            }
        }
        .bentoCard(.featured)
    }

    @ViewBuilder private var ticketList: some View {
        switch tickets.phase {
        case .loading:
            ForEach(MockSupportRepository.ticketFixtures(now: .now)) { SupportTicketRow(ticket: $0) }
                .skeleton(true)
        case .failed(let error):
            ErrorStateView(message: error.message, reference: error.reference,
                           isRetrying: tickets.isRetrying) { Task { await tickets.retry() } }
                .bentoCard()
        case .loaded(let items) where items.isEmpty:
            EmptyStateView(systemImage: "tray", title: "Хүсэлт алга",
                           message: "Таны илгээсэн гомдол, хүсэлт энд төлөвийн хамт харагдана.")
                .bentoCard()
        case .loaded(let items):
            ForEach(items) { SupportTicketRow(ticket: $0) }
        }
    }
}

// MARK: - Ticket row (FR-185)

struct SupportTicketRow: View {
    let ticket: SupportTicket

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(ticket.reference)
                    .font(AppTypography.caption.monospaced())
                    .foregroundStyle(AppColors.textSecondary)
                    .textSelection(.enabled)
                Spacer(minLength: AppSpacing.xs)
                StatusBadge(status: ticket.status.badge)
            }
            Text(ticket.subject)
                .font(AppTypography.cardTitle)
                .foregroundStyle(AppColors.textPrimary)
            Text("\(ticket.category.title) · Шинэчилсэн: \(AsOfLabel.format(ticket.updatedAt))")
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
            if let note = ticket.latestNote {
                Text(note)
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textPrimary)
                    .padding(AppSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.neutral.tint, in: AppRadius.shape(AppRadius.md))
            }
        }
        .bentoCard()
        .accessibilityElement(children: .combine)
    }
}

extension SupportTicketStatus {
    var badge: BadgeStatus {
        switch self {
        case .received:         .init(label: "Хүлээн авсан", systemImage: "tray.and.arrow.down.fill", tone: .info)
        case .inProgress:       .init(label: "Шийдвэрлэж байна", systemImage: "arrow.triangle.2.circlepath", tone: .info)
        case .awaitingCustomer: .init(label: "Таны хариу хүлээж байна", systemImage: "exclamationmark.bubble.fill", tone: .warning)
        case .resolved:         .init(label: "Шийдвэрлэсэн", systemImage: "checkmark.circle.fill", tone: .success)
        case .closed:           .init(label: "Хаагдсан", systemImage: "minus.circle.fill", tone: .neutral)
        case .unknown:          .init(label: "Тодорхойгүй", systemImage: "questionmark.circle.fill", tone: .neutral)
        }
    }
}

// MARK: - Shared pieces

struct SupportTile: View {
    let title: String
    let systemImage: String

    var body: some View {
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
        .contentShape(AppRadius.shape(AppRadius.card))
    }
}

struct SupportSectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(AppTypography.sectionTitle)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.top, AppSpacing.sm)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Support") {
    NavigationStack { SupportView(repository: MockSupportRepository(latency: .zero)) }
}
#Preview("Support — empty") {
    NavigationStack { SupportView(repository: MockSupportRepository(outcome: .empty, latency: .zero)) }
}
#Preview("Support — dark") {
    NavigationStack { SupportView(repository: MockSupportRepository(latency: .zero)) }
        .preferredColorScheme(.dark)
}
