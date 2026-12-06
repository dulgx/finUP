import SwiftUI

/// Five primary destinations (design-system.md §7, FR §6). Native TabView → system Liquid Glass tab bar.
struct RootTabView: View {
    let repository: any DashboardRepository

    var body: some View {
        TabView {
            Tab("Нүүр", systemImage: "house") {
                HomeView(repository: repository)
            }
            Tab("Зээл", systemImage: "banknote") {
                LoansView(repository: repository)
            }
            Tab("Гүйлгээ", systemImage: "list.bullet.rectangle") {
                PlaceholderTab(title: "Гүйлгээ", systemImage: "list.bullet.rectangle",
                               message: "Гүйлгээний түүх, баримт, хуулга энд харагдана.")
            }
            Tab("Мэдэгдэл", systemImage: "bell") {
                PlaceholderTab(title: "Мэдэгдэл", systemImage: "bell",
                               message: "Төлөлтийн сануулга, хүсэлтийн төлөв энд ирнэ.")
            }
            Tab("Профайл", systemImage: "person.crop.circle") {
                ProfilePlaceholder()
            }
        }
    }
}

/// Зээл tab — active and past loans, current application (FR-125).
struct LoansView: View {
    @State private var viewModel: HomeViewModel

    init(repository: any DashboardRepository) {
        _viewModel = State(initialValue: HomeViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                    switch viewModel.phase {
                    case .loading:
                        ProgressView().frame(maxWidth: .infinity).padding(.top, AppSpacing.huge)
                    case .failed(let error):
                        ErrorStateView(message: error.message, reference: error.reference,
                                       isRetrying: viewModel.isRetrying) { Task { await viewModel.retry() } }
                            .bentoCard()
                    case .loaded(let snapshot, _):
                        loaded(snapshot)
                    }
                }
                .padding(.horizontal, AppSpacing.screenMargin)
                .padding(.bottom, AppSpacing.xl)
            }
            .background(AppColors.background)
            .navigationTitle("Зээл")
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .navigationDestination(for: Loan.self) { LoanDetailView(loan: $0) }
        }
    }

    @ViewBuilder private func loaded(_ snapshot: DashboardSnapshot) -> some View {
        if let application = snapshot.application, application.isInProgress {
            ApplicationStatusCard(application: application, emphasis: .standard)
        }
        let active = snapshot.loans.filter { $0.status != .closed }
        let closed = snapshot.loans.filter { $0.status == .closed }
        if !active.isEmpty {
            sectionTitle("Идэвхтэй")
            ForEach(active) { loan in
                NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                    .buttonStyle(.plain)
            }
        }
        if !closed.isEmpty {
            sectionTitle("Хаагдсан")
            ForEach(closed) { loan in
                NavigationLink(value: loan) { OutstandingBalanceCard(loan: loan, emphasis: .standard) }
                    .buttonStyle(.plain)
            }
        }
        if snapshot.loans.isEmpty && snapshot.application == nil {
            EmptyStateView(systemImage: "banknote", title: "Танд зээл байхгүй байна",
                           message: "Зээлийн бүтээгдэхүүнүүдтэй танилцаж, боломжоо шалгаарай.")
                .bentoCard()
            ProductsCard(products: snapshot.products) { _ in }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.sectionTitle)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.top, AppSpacing.sm)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct PlaceholderTab: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        NavigationStack {
            ScrollView {
                EmptyStateView(systemImage: systemImage, title: "Удахгүй", message: message)
                    .bentoCard()
                    .padding(AppSpacing.screenMargin)
            }
            .background(AppColors.background)
            .navigationTitle(title)
        }
    }
}

private struct ProfilePlaceholder: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Хувийн мэдээлэл", systemImage: "person")
                    Label("Аюулгүй байдал", systemImage: "lock")
                    Label("Тусламж", systemImage: "questionmark.circle")
                } footer: {
                    Text("Профайлын хэсэг Phase 07-д хэрэгжинэ.")
                }
                .foregroundStyle(AppColors.textSecondary)
                #if DEBUG
                Section("Хөгжүүлэгч") {
                    NavigationLink("Design system gallery") { GalleryRootView(embedded: true) }
                }
                #endif
            }
            .navigationTitle("Профайл")
        }
    }
}
