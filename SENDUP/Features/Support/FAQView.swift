import SwiftUI

/// Түгээмэл асуулт — searchable, expandable FAQ (FR-181). Pushable; no own `NavigationStack`.
struct FAQView: View {
    private let repository: any SupportRepository
    @State private var loader: SupportLoader<[FAQItem]>
    @State private var query = ""
    @State private var expanded: Set<FAQItem.ID> = []

    init(repository: any SupportRepository) {
        self.repository = repository
        _loader = State(initialValue: SupportLoader { try await repository.loadFAQ() })
    }

    var body: some View {
        content
            .background(AppColors.background)
            .navigationTitle("Түгээмэл асуулт")
            .navigationBarTitleDisplayMode(.inline)
            .task { await loader.load() }
    }

    @ViewBuilder private var content: some View {
        switch loader.phase {
        case .loading:
            List {
                ForEach(MockSupportRepository.faq.prefix(6)) { item in
                    Text(item.question).font(AppTypography.body)
                }
                .listRowBackground(AppColors.surface)
            }
            .scrollContentBackground(.hidden)
            .skeleton(true)

        case .failed(let error):
            ScrollView {
                ErrorStateView(message: error.message, reference: error.reference,
                               isRetrying: loader.isRetrying) { Task { await loader.retry() } }
                    .bentoCard()
                    .padding(AppSpacing.screenMargin)
            }

        case .loaded(let items):
            list(items)
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: "Асуултаас хайх")
                .refreshable { await loader.refresh() }
        }
    }

    private func list(_ items: [FAQItem]) -> some View {
        let results = FAQSearch.filter(items, query: query)
        let isSearching = !FAQSearch.tokens(query).isEmpty
        return List {
            if results.isEmpty {
                Section {
                    EmptyStateView(
                        systemImage: isSearching ? "magnifyingglass" : "questionmark.circle",
                        title: isSearching ? "Хариулт олдсонгүй" : "Асуулт алга",
                        message: isSearching
                            ? "Өөр үгээр хайж үзнэ үү, эсвэл бидэнтэй холбогдоорой."
                            : "Түгээмэл асуултууд удахгүй нэмэгдэнэ.")
                    NavigationLink { ContactView(repository: repository) } label: {
                        Label("Холбоо барих", systemImage: "phone")
                            .foregroundStyle(AppColors.primaryText)
                    }
                }
                .listRowBackground(AppColors.surface)
            } else if isSearching {
                // Flat, relevance-ordered results while searching.
                Section {
                    ForEach(results) { row($0) }
                } header: {
                    header("\(results.count) хариулт")
                }
            } else {
                ForEach(topics(results), id: \.self) { topic in
                    Section {
                        ForEach(results.filter { $0.topic == topic }) { row($0) }
                    } header: {
                        header(topic)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func row(_ item: FAQItem) -> some View {
        DisclosureGroup(isExpanded: expansion(for: item.id)) {
            Text(item.answer)
                .font(AppTypography.supporting)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.vertical, AppSpacing.xxs)
        } label: {
            Text(item.question)
                .font(AppTypography.body.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
                .frame(minHeight: AppHitTarget.minimum, alignment: .leading)
        }
        .tint(AppColors.primaryText)
        .listRowBackground(AppColors.surface)
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.supporting.weight(.semibold))
            .foregroundStyle(AppColors.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    /// Topics in first-appearance order.
    private func topics(_ items: [FAQItem]) -> [String] {
        var seen: Set<String> = []
        return items.compactMap { seen.insert($0.topic).inserted ? $0.topic : nil }
    }

    private func expansion(for id: FAQItem.ID) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(id) },
            set: { isOn in
                if isOn { expanded.insert(id) } else { expanded.remove(id) }
            })
    }
}

#Preview("FAQ") {
    NavigationStack { FAQView(repository: MockSupportRepository(latency: .zero)) }
}
#Preview("FAQ — error") {
    NavigationStack { FAQView(repository: MockSupportRepository(outcome: .failure, latency: .zero)) }
}
