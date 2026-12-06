import SwiftUI

/// Холбоо барих — official channels and service hours (FR-182). Pushable; no own `NavigationStack`.
struct ContactView: View {
    @State private var loader: SupportLoader<SupportContact>

    init(repository: any SupportRepository) {
        _loader = State(initialValue: SupportLoader { try await repository.loadContact() })
    }

    var body: some View {
        content
            .background(AppColors.background)
            .navigationTitle("Холбоо барих")
            .navigationBarTitleDisplayMode(.inline)
            .task { await loader.load() }
    }

    @ViewBuilder private var content: some View {
        switch loader.phase {
        case .loading:
            List {
                contactSections(MockSupportRepository.contact)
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
        case .loaded(let contact):
            List {
                contactSections(contact)
            }
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder private func contactSections(_ contact: SupportContact) -> some View {
        Section {
            if let url = URL(string: "tel:\(contact.phone)") {
                Link(destination: url) {
                    channelRow(title: contact.phoneDisplay, detail: contact.phoneHours, systemImage: "phone.fill")
                }
                .accessibilityLabel("Залгах, \(contact.phoneDisplay)")
                .accessibilityHint(contact.phoneHours)
            }
            if let url = URL(string: "mailto:\(contact.email)") {
                Link(destination: url) {
                    channelRow(title: contact.email, detail: "Ажлын 1 өдөрт хариулна", systemImage: "envelope.fill")
                }
                .accessibilityLabel("Имэйл бичих, \(contact.email)")
            }
        } header: {
            header("Лавлах төв")
        } footer: {
            Text("Ажилтан таны нууц үг, нэг удаагийн кодыг хэзээ ч асуухгүй.")
                .font(AppTypography.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
        .listRowBackground(AppColors.surface)

        Section {
            ForEach(contact.branches) { branch in
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(branch.name)
                        .font(AppTypography.body.weight(.semibold))
                        .foregroundStyle(AppColors.textPrimary)
                    Text(branch.address)
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                    ForEach(branch.hours, id: \.self) { line in
                        Label(line, systemImage: "clock")
                            .font(AppTypography.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                            .monospacedDigit()
                    }
                }
                .padding(.vertical, AppSpacing.xxs)
                .accessibilityElement(children: .combine)
            }
        } header: {
            header("Салбарууд")
        }
        .listRowBackground(AppColors.surface)
    }

    private func channelRow(title: String, detail: String, systemImage: String) -> some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: AppIconSize.md, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: AppHitTarget.minimum, height: AppHitTarget.minimum)
                .background(AppColors.primarySoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(title)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                Text(detail)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(AppTypography.footnote.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.supporting.weight(.semibold))
            .foregroundStyle(AppColors.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Contact") {
    NavigationStack { ContactView(repository: MockSupportRepository(latency: .zero)) }
}
