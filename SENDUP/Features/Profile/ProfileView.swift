import SwiftUI

/// Профайл tab root — identity, security, preferences, support, legal, sign out
/// (FR §7.20, design-system.md §7 Module: Profile).
struct ProfileView: View {
    @State private var viewModel: ProfileViewModel
    private let supportRepository: any SupportRepository
    private let onSignOut: () -> Void

    @AppStorage(AppStorageKey.hideBalances) private var hideBalances = false
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system.rawValue
    @AppStorage(ProfileStorageKey.biometricSignIn) private var biometricSignIn = false
    @State private var confirmsSignOut = false
    @State private var showsPasscodeNotice = false
    @State private var isTogglingBiometrics = false
    @Environment(\.scenePhase) private var scenePhase

    /// - Parameter onSignOut: Called after the session has ended so the shell can show sign-in.
    init(repository: any ProfileRepository, supportRepository: any SupportRepository,
         onSignOut: @escaping () -> Void = {}) {
        self.init(viewModel: ProfileViewModel(repository: repository),
                  supportRepository: supportRepository, onSignOut: onSignOut)
    }

    /// Previews and tests inject a view model with a fixed biometric client.
    init(viewModel: ProfileViewModel, supportRepository: any SupportRepository,
         onSignOut: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: viewModel)
        self.supportRepository = supportRepository
        self.onSignOut = onSignOut
    }

    var body: some View {
        NavigationStack {
            List {
                identitySections
                securitySection
                preferencesSection
                supportSection
                legalSection
                signOutSection
                #if DEBUG
                Section {
                    NavigationLink("Design system gallery") { GalleryRootView(embedded: true) }
                } header: {
                    ProfileSectionHeader(text: "Хөгжүүлэгч")
                }
                .listRowBackground(AppColors.surface)
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.background)
            .tint(AppColors.primaryText)
            .navigationTitle("Профайл")
            .refreshable { await viewModel.refresh() }
            .task { await viewModel.load() }
            .onChange(of: scenePhase) { _, phase in
                // Biometric enrollment may have changed in iOS Settings.
                if phase == .active { viewModel.refreshBiometricAvailability() }
            }
            .alert("Удахгүй", isPresented: $showsPasscodeNotice) {
                Button("Ойлголоо", role: .cancel) {}
            } message: {
                Text("Нууц код солих боломж нэвтрэх хэсэгтэй хамт нэмэгдэнэ.")
            }
        }
        // On the stack, not the root list, so alerts also show over pushed screens.
        .profileAlerts(viewModel)
    }

    // MARK: Identity

    @ViewBuilder private var identitySections: some View {
        switch viewModel.phase {
        case .loading:
            Section {
                ProfileHeader(profile: MockProfileRepository.fixture().profile)
                    .skeleton(true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

        case .failed(let error):
            Section {
                ErrorStateView(message: error.message, reference: error.reference,
                               isRetrying: viewModel.isRetrying) { Task { await viewModel.retry() } }
                    .bentoCard()
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

        case .loaded:
            if let snapshot = viewModel.snapshot {
                Section {
                    ProfileHeader(profile: snapshot.profile)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    NavigationLink {
                        PersonalInfoView(viewModel: viewModel)
                    } label: {
                        ProfileRowLabel(title: "Хувийн мэдээлэл", systemImage: "person.text.rectangle")
                    }
                } header: {
                    ProfileSectionHeader(text: "Миний мэдээлэл", index: 1)
                }
                .listRowBackground(AppColors.surface)
            }
        }
    }

    // MARK: Security (FR-174, FR-177)

    private var securitySection: some View {
        Section {
            Button {
                showsPasscodeNotice = true
            } label: {
                ProfileRowLabel(title: "Нууц код солих", systemImage: "lock.rotation", showsChevron: true)
            }
            .foregroundStyle(AppColors.textPrimary)

            biometricRow

            if viewModel.snapshot != nil {
                NavigationLink {
                    DevicesView(viewModel: viewModel)
                } label: {
                    ProfileRowLabel(title: "Идэвхтэй төхөөрөмжүүд", systemImage: "iphone.gen3",
                                    value: "\(viewModel.snapshot?.devices.count ?? 0)")
                }
            }
        } header: {
            ProfileSectionHeader(text: "Аюулгүй байдал", index: 2)
        }
        .listRowBackground(AppColors.surface)
    }

    @ViewBuilder private var biometricRow: some View {
        let availability = viewModel.biometricAvailability
        let kind = availability.kind
        let title = "\(kind?.title ?? "Face ID")-ээр нэвтрэх"
        switch availability {
        case .available:
            Toggle(isOn: biometricBinding) {
                ProfileRowLabel(title: title, systemImage: kind?.systemImage ?? "faceid")
            }
            .tint(AppColors.primaryFill)
            .disabled(isTogglingBiometrics)
        case .notEnrolled, .unavailable:
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                ProfileRowLabel(title: title, systemImage: kind?.systemImage ?? "faceid")
                Text(availability == .unavailable
                     ? "Энэ төхөөрөмж дээр боломжгүй."
                     : "iPhone-ийн Тохиргоо хэсгээс \(kind?.title ?? "Face ID") бүртгүүлнэ үү.")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var biometricBinding: Binding<Bool> {
        Binding(
            get: { biometricSignIn },
            set: { newValue in
                isTogglingBiometrics = true
                Task {
                    biometricSignIn = await viewModel.biometricToggleResult(enable: newValue)
                    isTogglingBiometrics = false
                }
            })
    }

    // MARK: Preferences (FR-170, FR-179, §6.5)

    private var preferencesSection: some View {
        Section {
            Toggle(isOn: $hideBalances) {
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    ProfileRowLabel(title: "Дүн нуух", systemImage: hideBalances ? "eye.slash" : "eye")
                    Text("Үлдэгдэл, төлбөрийн дүнг \(MoneyFormat.masked) хэлбэрээр харуулна. Удаан дарж түр харна.")
                        .font(AppTypography.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
            .tint(AppColors.primaryFill)
            .sensoryFeedback(.selection, trigger: hideBalances)

            Picker(selection: $appearance) {
                ForEach(AppAppearance.allCases) { Text($0.title).tag($0.rawValue) }
            } label: {
                ProfileRowLabel(title: "Харагдах байдал", systemImage: "circle.lefthalf.filled")
            }
            .pickerStyle(.menu)
            .tint(AppColors.textSecondary)
            .sensoryFeedback(.selection, trigger: appearance)

            if viewModel.snapshot != nil {
                NavigationLink {
                    NotificationPreferencesView(viewModel: viewModel)
                } label: {
                    ProfileRowLabel(title: "Мэдэгдлийн тохиргоо", systemImage: "bell.badge")
                }
            }

            ProfileRowLabel(title: "Хэл", systemImage: "globe", value: "Монгол")
                .accessibilityHint("Одоогоор зөвхөн монгол хэл дэмжигдэнэ")
        } header: {
            ProfileSectionHeader(text: "Тохиргоо", index: 3)
        }
        .listRowBackground(AppColors.surface)
    }

    // MARK: Support (FR §7.21)

    private var supportSection: some View {
        Section {
            NavigationLink { SupportView(repository: supportRepository) } label: {
                ProfileRowLabel(title: "Тусламж, гомдол", systemImage: "lifepreserver")
            }
            NavigationLink { FAQView(repository: supportRepository) } label: {
                ProfileRowLabel(title: "Түгээмэл асуулт", systemImage: "questionmark.circle")
            }
            NavigationLink { ContactView(repository: supportRepository) } label: {
                ProfileRowLabel(title: "Холбоо барих", systemImage: "phone")
            }
        } header: {
            ProfileSectionHeader(text: "Тусламж", index: 4)
        }
        .listRowBackground(AppColors.surface)
    }

    // MARK: Legal (FR-175)

    @ViewBuilder private var legalSection: some View {
        if let documents = viewModel.snapshot?.legalDocuments, !documents.isEmpty {
            Section {
                ForEach(documents) { document in
                    NavigationLink { LegalDocumentView(document: document) } label: {
                        ProfileRowLabel(title: document.title, systemImage: "doc.text")
                    }
                }
            } header: {
                ProfileSectionHeader(text: "Хууль, эрх зүй", index: 5)
            }
            .listRowBackground(AppColors.surface)
        }
    }

    // MARK: Sign out

    private var signOutSection: some View {
        Section {
            Button(role: .destructive) {
                confirmsSignOut = true
            } label: {
                HStack {
                    Spacer()
                    if viewModel.isSigningOut {
                        ProgressView()
                    } else {
                        Text("Гарах").font(AppTypography.body.weight(.semibold))
                    }
                    Spacer()
                }
                .frame(minHeight: AppHitTarget.minimum)
            }
            .foregroundStyle(AppColors.danger.text)
            .disabled(viewModel.isSigningOut)
            .accessibilityLabel("Аппликейшнээс гарах")
            .confirmationDialog("Аппликейшнээс гарах уу?", isPresented: $confirmsSignOut,
                                titleVisibility: .visible) {
                Button("Гарах", role: .destructive) {
                    Task { if await viewModel.signOut() { onSignOut() } }
                }
                Button("Болих", role: .cancel) {}
            } message: {
                Text("Дахин нэвтрэхдээ утасны дугаар болон нууц кодоо ашиглана.")
            }
        } footer: {
            Text(AppVersion.display)
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.md)
                .accessibilityLabel("Хувилбар \(AppVersion.display)")
        }
        .listRowBackground(AppColors.surface)
    }
}

// MARK: - Header

struct ProfileHeader: View {
    let profile: CustomerProfile
    @ScaledMetric(relativeTo: .largeTitle) private var nameSize: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(alignment: .top) {
                Kicker(text: "Таны профайл")
                Spacer(minLength: AppSpacing.sm)
                // Inverted on the green masthead: navy disc, mint heavy-italic initials.
                Text(profile.initials)
                    .font(AppTypography.sectionTitle.weight(.heavy))
                    .foregroundStyle(AppColors.mint)
                    .frame(width: 56, height: 56)
                    .background(AppColors.textOnPrimary, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(profile.fullName)
                    .font(MastheadFont.font(size: min(nameSize, 56)))
                    .tracking(-0.8)
                    .foregroundStyle(AppColors.textOnPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(PhoneMasking.masked(profile.phone))
                    .font(AppTypography.supporting)
                    .foregroundStyle(AppColors.textOnPrimaryMuted)
                    .monospacedDigit()
                    .accessibilityLabel("Утас, сүүлийн хоёр орон \(String(profile.phone.suffix(2)))")
            }
            StatusBadge(status: profile.verification.badge)
        }
        .mastheadCard()
        .accessibilityElement(children: .combine)
    }
}

extension VerificationStatus {
    var badge: BadgeStatus {
        switch self {
        case .verified:    .init(label: "Баталгаажсан", systemImage: "checkmark.seal.fill", tone: .success)
        case .pending:     .init(label: "Баталгаажуулж байна", systemImage: "hourglass", tone: .info)
        case .notVerified: .init(label: "Баталгаажаагүй", systemImage: "exclamationmark.shield.fill", tone: .warning)
        case .unknown:     .init(label: "Тодорхойгүй", systemImage: "questionmark.circle.fill", tone: .neutral)
        }
    }
}

// MARK: - Shared rows

struct ProfileRowLabel: View {
    let title: String
    let systemImage: String
    var value: String?
    /// For `Button` rows that push-like behave; `NavigationLink` draws its own chevron.
    var showsChevron = false

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            // One icon system: outlined glyph, monochrome, on a soft green tile.
            Image(systemName: systemImage)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: AppIconSize.sm, weight: .semibold))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: 32, height: 32)
                .background(AppColors.primarySoft, in: AppRadius.shape(AppRadius.sm))
                .accessibilityHidden(true)
            Text(title)
                .font(AppTypography.body)
                .foregroundStyle(AppColors.textPrimary)
            Spacer(minLength: AppSpacing.xs)
            if let value {
                Text(value)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .monospacedDigit()
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(AppTypography.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: AppHitTarget.minimum)
        .accessibilityElement(children: .combine)
    }
}

/// List section opener. With `index` it is the editorial "01  Аюулгүй байдал"; without, a quiet label
/// (used on detail screens, where numbering would be noise).
struct ProfileSectionHeader: View {
    let text: String
    var index: Int?

    var body: some View {
        if let index {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                Text(String(format: "%02d", index))
                    .font(AppTypography.footnote.weight(.heavy).monospacedDigit())
                    .foregroundStyle(AppColors.primaryText)
                    .accessibilityHidden(true)
                Text(text)
                    .font(AppTypography.cardTitle.weight(.heavy).italic())
                    .foregroundStyle(AppColors.textPrimary)
            }
            .textCase(nil)
            .padding(.top, AppSpacing.sm)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
        } else {
            Text(text)
                .font(AppTypography.supporting.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

enum AppVersion {
    /// "Хувилбар 1.0 (1)"
    static var display: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Хувилбар \(version) (\(build))"
    }
}

// MARK: - Alerts shared by Profile screens

private struct ProfileAlerts: ViewModifier {
    @Bindable var viewModel: ProfileViewModel

    func body(content: Content) -> some View {
        content
            .alert("Алдаа гарлаа", isPresented: errorBinding, presenting: viewModel.actionError) { _ in
                Button("Ойлголоо", role: .cancel) {}
            } message: { error in
                Text("\(error.message)\nЛавлах код: \(error.reference)")
            }
            .alert("Амжилттай", isPresented: noticeBinding, presenting: viewModel.notice) { _ in
                Button("Ойлголоо", role: .cancel) {}
            } message: { Text($0) }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { viewModel.actionError != nil }, set: { if !$0 { viewModel.actionError = nil } })
    }

    private var noticeBinding: Binding<Bool> {
        Binding(get: { viewModel.notice != nil }, set: { if !$0 { viewModel.notice = nil } })
    }
}

extension View {
    /// Error and confirmation alerts driven by `ProfileViewModel`. Attach once, to the `NavigationStack`.
    func profileAlerts(_ viewModel: ProfileViewModel) -> some View {
        modifier(ProfileAlerts(viewModel: viewModel))
    }
}

#Preview("Profile") {
    ProfileView(viewModel: ProfileViewModel(repository: MockProfileRepository(latency: .zero),
                                            biometrics: .fixed(.available(.faceID))),
                supportRepository: MockSupportRepository(latency: .zero))
}
#Preview("Profile — error") {
    ProfileView(viewModel: ProfileViewModel(repository: MockProfileRepository(outcome: .failure, latency: .zero),
                                            biometrics: .fixed(.notEnrolled(.faceID))),
                supportRepository: MockSupportRepository(latency: .zero))
}
#Preview("Profile — dark, AX") {
    ProfileView(viewModel: ProfileViewModel(repository: MockProfileRepository(latency: .zero),
                                            biometrics: .fixed(.unavailable)),
                supportRepository: MockSupportRepository(latency: .zero))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
