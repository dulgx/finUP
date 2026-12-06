import SwiftUI

/// Loan application flow (FR §7.5–7.10, design-system.md §8).
///
/// Product → amount & term → consent → identity → income → review → submitted → tracking.
/// Present it full-screen or as a sheet; it owns its `NavigationStack`.
///
/// ```swift
/// .fullScreenCover(isPresented: $applying) {
///     LoanApplicationFlow(repository: MockApplicationRepository()) { summary in
///         applying = false
///         // `summary` is non-nil when an application was submitted.
///     }
/// }
/// ```
struct LoanApplicationFlow: View {
    @State private var viewModel: LoanApplicationViewModel
    @State private var confirmingExit = false
    private let repository: any ApplicationRepository
    private let onFinish: (ApplicationSummary?) -> Void

    init(repository: any ApplicationRepository, product: LoanProduct? = nil,
         onFinish: @escaping (ApplicationSummary?) -> Void) {
        self.repository = repository
        self.onFinish = onFinish
        _viewModel = State(initialValue: LoanApplicationViewModel(repository: repository, product: product))
    }

    var body: some View {
        NavigationStack(path: $viewModel.path) {
            root
                .navigationDestination(for: ApplicationRoute.self, destination: destination)
        }
        .task { await viewModel.load() }
        .interactiveDismissDisabled(viewModel.draft.hasUserInput && viewModel.receipt == nil)
        .confirmationDialog("Хүсэлтээс гарах уу?", isPresented: $confirmingExit, titleVisibility: .visible) {
            Button("Гарах", role: .destructive) { onFinish(nil) }
            Button("Үргэлжлүүлэх", role: .cancel) {}
        } message: {
            Text("Оруулсан мэдээлэл хадгалагдахгүй.")
        }
        .sensoryFeedback(.error, trigger: viewModel.validationFailures)
    }

    // MARK: Routing

    @ViewBuilder private var root: some View {
        switch viewModel.setupPhase {
        case .loading:
            SetupLoadingView(onClose: close)
        case .failed(let error):
            SetupFailedView(error: error, isOffline: viewModel.isOffline,
                            onRetry: { Task { await viewModel.load() } }, onClose: close)
        case .loaded:
            stepView(viewModel.steps.first ?? .product)
        }
    }

    @ViewBuilder private func destination(_ route: ApplicationRoute) -> some View {
        switch route {
        case .step(let step):
            stepView(step)
        case .receipt:
            if let receipt = viewModel.receipt {
                ApplicationReceiptView(receipt: receipt,
                                       onTrack: viewModel.showTracking,
                                       onDone: { onFinish(receipt.summary) })
            }
        case .tracking(let id):
            ApplicationTrackingView(repository: repository, applicationID: id)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Хаах") { onFinish(viewModel.receipt?.summary) }
                    }
                }
        }
    }

    @ViewBuilder private func stepView(_ step: ApplicationStep) -> some View {
        switch step {
        case .product:    ProductSelectionStep(viewModel: viewModel, onClose: close)
        case .calculator: CalculatorStep(viewModel: viewModel, onClose: close)
        case .consent:    ConsentStep(viewModel: viewModel, onClose: close)
        case .identity:   IdentityStep(viewModel: viewModel, onClose: close)
        case .income:     IncomeStep(viewModel: viewModel, onClose: close)
        case .review:     ReviewStep(viewModel: viewModel, onClose: close)
        }
    }

    private func close() {
        if let receipt = viewModel.receipt {
            onFinish(receipt.summary)
        } else if viewModel.draft.hasUserInput {
            confirmingExit = true
        } else {
            onFinish(nil)
        }
    }
}

// MARK: - Step scaffold

/// Shared layout of every step: step indicator, offline banner, scrolling content,
/// and a pinned primary action. Forms sit on solid surfaces (§5).
struct ApplicationStepScaffold<Content: View>: View {
    let step: ApplicationStep
    let position: (index: Int, total: Int)
    var isOffline = false
    let primaryTitle: String
    var primarySystemImage: String?
    var isPrimaryLoading = false
    /// Shown under the button, e.g. why it is disabled.
    var footnote: String?
    let onPrimary: () -> Void
    let onClose: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                ApplicationStepIndicator(step: step, index: position.index, total: position.total)
                    .padding(.bottom, AppSpacing.xs)
                if isOffline { OfflineBanner() }
                content
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.vertical, AppSpacing.md)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppColors.background)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.xs) {
                AppButton(title: primaryTitle, systemImage: primarySystemImage,
                          isLoading: isPrimaryLoading, action: onPrimary)
                if let footnote {
                    Text(footnote)
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, AppSpacing.screenMargin)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xs)
            .background(AppColors.background)
            .overlay(alignment: .top) { Divider().overlay(AppColors.hairline) }
        }
        .navigationTitle(step.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Хаах", systemImage: "xmark", action: onClose)
                    .accessibilityLabel("Хүсэлтийг хаах")
            }
        }
    }
}

/// "АЛХАМ 2 / 6" + segmented progress (FR-059, design-system §8).
struct ApplicationStepIndicator: View {
    let step: ApplicationStep
    let index: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(spacing: AppSpacing.xxs) {
                ForEach(1...max(total, 1), id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? AppColors.primaryFill : AppColors.hairline)
                        .frame(height: 4)
                }
            }
            Text("Алхам \(index) / \(total)".uppercased())
                .font(AppTypography.caption.weight(.semibold))
                .tracking(0.4)
                .foregroundStyle(AppColors.textSecondary)
                .monospacedDigit()
            Text(step.title)
                .font(AppTypography.pageTitle)
                .foregroundStyle(AppColors.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Алхам \(index) / \(total): \(step.title)")
    }
}

// MARK: - Setup states

private struct SetupLoadingView: View {
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            ForEach(0..<3, id: \.self) { _ in
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Хэрэглээний зээл").font(AppTypography.cardTitle)
                    Text("\(MoneyFormat.amount(10_000_000)) хүртэл · сарын 2.4%-аас").font(AppTypography.footnote)
                }
                .bentoCard()
            }
            Spacer()
        }
        .skeleton(true)
        .padding(AppSpacing.screenMargin)
        .background(AppColors.background)
        .navigationTitle("Зээлийн хүсэлт")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Хаах", systemImage: "xmark", action: onClose)
            }
        }
    }
}

private struct SetupFailedView: View {
    let error: RepositoryError
    let isOffline: Bool
    let onRetry: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.cardGap) {
                if isOffline { OfflineBanner() }
                ErrorStateView(message: error.message, reference: error.reference, retry: onRetry)
                    .bentoCard()
            }
            .padding(AppSpacing.screenMargin)
        }
        .background(AppColors.background)
        .navigationTitle("Зээлийн хүсэлт")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Хаах", systemImage: "xmark", action: onClose)
            }
        }
    }
}

// MARK: - Previews

#Preview("Flow · light") {
    LoanApplicationFlow(repository: MockApplicationRepository(latency: .milliseconds(300))) { _ in }
}

#Preview("Flow · dark, preselected product") {
    LoanApplicationFlow(repository: MockApplicationRepository(latency: .milliseconds(300)),
                        product: MockDashboardRepository.products[0]) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Flow · setup failure") {
    LoanApplicationFlow(repository: MockApplicationRepository(scenario: .setupFailure, latency: .zero)) { _ in }
}
