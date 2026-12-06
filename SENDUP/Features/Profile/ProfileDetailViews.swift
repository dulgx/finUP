import SwiftUI

// Screens pushed from the Profile tab. They share the tab's `ProfileViewModel`;
// alerts are attached once on the tab's NavigationStack (`.profileAlerts`).

// MARK: - Personal information (FR-172, FR-173)

struct PersonalInfoView: View {
    let viewModel: ProfileViewModel
    @State private var confirmingChange: ContactChangeKind?

    var body: some View {
        List {
            if let profile = viewModel.snapshot?.profile {
                Section {
                    LabeledContent("Овог", value: profile.lastName)
                    LabeledContent("Нэр", value: profile.firstName)
                    LabeledContent("Регистрийн дугаар", value: profile.registerNumberMasked)
                    LabeledContent("Баталгаажуулалт") { StatusBadge(status: profile.verification.badge) }
                } header: {
                    ProfileSectionHeader(text: "Иргэний мэдээлэл")
                } footer: {
                    Text("Овог, нэр, регистрийн дугаарыг зөвхөн иргэний үнэмлэхээр баталгаажуулж өөрчилнө. Салбарт хандана уу.")
                        .font(AppTypography.footnote)
                }
                .listRowBackground(AppColors.surface)

                Section {
                    LabeledContent("Утас") {
                        Text(PhoneMasking.masked(profile.phone)).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Утас, сүүлийн хоёр орон \(String(profile.phone.suffix(2)))")
                    LabeledContent("Имэйл", value: profile.email ?? "Бүртгэлгүй")
                    if let address = profile.address {
                        LabeledContent("Хаяг", value: address)
                    }
                } header: {
                    ProfileSectionHeader(text: "Холбоо барих")
                }
                .listRowBackground(AppColors.surface)

                Section {
                    changeButton(.phone, title: "Утасны дугаар солих", systemImage: "phone.arrow.right")
                    changeButton(.email, title: "Имэйл солих", systemImage: "envelope.arrow.triangle.branch")
                } footer: {
                    Text("Шинэ утас, имэйлийг нэг удаагийн кодоор баталгаажуулна.")
                        .font(AppTypography.footnote)
                }
                .listRowBackground(AppColors.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.background)
        .foregroundStyle(AppColors.textPrimary)
        .navigationTitle("Хувийн мэдээлэл")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(confirmTitle, isPresented: confirmBinding, titleVisibility: .visible,
                            presenting: confirmingChange) { kind in
            Button("Хүсэлт илгээх") { Task { await viewModel.requestContactChange(kind) } }
            Button("Болих", role: .cancel) {}
        } message: { _ in
            Text("Таны хүсэлтийг бүртгэсний дараа баталгаажуулах код илгээнэ.")
        }
    }

    private func changeButton(_ kind: ContactChangeKind, title: String, systemImage: String) -> some View {
        Button {
            confirmingChange = kind
        } label: {
            HStack {
                ProfileRowLabel(title: title, systemImage: systemImage)
                if viewModel.pendingContactChange == kind { ProgressView() }
            }
        }
        .disabled(viewModel.pendingContactChange != nil)
    }

    private var confirmTitle: String {
        confirmingChange == .email ? "Имэйл солих хүсэлт илгээх үү?" : "Утасны дугаар солих хүсэлт илгээх үү?"
    }

    private var confirmBinding: Binding<Bool> {
        Binding(get: { confirmingChange != nil }, set: { if !$0 { confirmingChange = nil } })
    }
}

// MARK: - Active devices

struct DevicesView: View {
    let viewModel: ProfileViewModel
    @State private var confirmingDevice: TrustedDevice?

    var body: some View {
        List {
            if let current = viewModel.snapshot?.devices.first(where: \.isCurrent) {
                Section {
                    DeviceRow(device: current, isPending: false)
                } header: {
                    ProfileSectionHeader(text: "Энэ төхөөрөмж")
                }
                .listRowBackground(AppColors.surface)
            }

            Section {
                if viewModel.otherDevices.isEmpty {
                    Text("Өөр төхөөрөмж холбогдоогүй байна.")
                        .font(AppTypography.supporting)
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(minHeight: AppHitTarget.minimum)
                }
                ForEach(viewModel.otherDevices) { device in
                    HStack(spacing: AppSpacing.sm) {
                        DeviceRow(device: device, isPending: viewModel.pendingDeviceIDs.contains(device.id))
                        Button("Гаргах", role: .destructive) { confirmingDevice = device }
                            .buttonStyle(.borderless)
                            .foregroundStyle(AppColors.danger.text)
                            .frame(minWidth: AppHitTarget.minimum, minHeight: AppHitTarget.minimum)
                            .disabled(viewModel.pendingDeviceIDs.contains(device.id))
                            .accessibilityLabel("«\(device.name)»-аас гаргах")
                    }
                }
            } header: {
                ProfileSectionHeader(text: "Бусад төхөөрөмж")
            } footer: {
                Text("Танихгүй төхөөрөмж харагдвал түүнийг гаргаад нууц кодоо солино уу.")
                    .font(AppTypography.footnote)
            }
            .listRowBackground(AppColors.surface)
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.background)
        .navigationTitle("Идэвхтэй төхөөрөмжүүд")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(confirmingDevice.map { "«\($0.name)»-аас гаргах уу?" } ?? "",
                            isPresented: confirmBinding, titleVisibility: .visible,
                            presenting: confirmingDevice) { device in
            Button("Гаргах", role: .destructive) { Task { await viewModel.signOutDevice(device.id) } }
            Button("Болих", role: .cancel) {}
        } message: { _ in
            Text("Тухайн төхөөрөмж дээр дахин нэвтрэх шаардлагатай болно.")
        }
    }

    private var confirmBinding: Binding<Bool> {
        Binding(get: { confirmingDevice != nil }, set: { if !$0 { confirmingDevice = nil } })
    }
}

private struct DeviceRow: View {
    let device: TrustedDevice
    let isPending: Bool

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: device.model.hasPrefix("iPad") ? "ipad" : "iphone")
                .font(.system(size: AppIconSize.lg))
                .foregroundStyle(AppColors.primaryText)
                .frame(width: AppIconSize.xl)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(device.name)
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundStyle(AppColors.textPrimary)
                Text(detail)
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
            Spacer(minLength: 0)
            if isPending { ProgressView() }
        }
        .frame(minHeight: AppHitTarget.minimum)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let activity = device.isCurrent ? "Одоо идэвхтэй" : "Сүүлд: \(AsOfLabel.format(device.lastActiveAt))"
        return [device.model, device.location, activity].compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Notification preferences (FR-170)

struct NotificationPreferencesView: View {
    let viewModel: ProfileViewModel

    var body: some View {
        List {
            Section {
                ForEach(viewModel.snapshot?.notificationPreferences ?? []) { preference in
                    Toggle(isOn: binding(for: preference)) {
                        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                            Text(preference.kind.title)
                                .font(AppTypography.body)
                                .foregroundStyle(AppColors.textPrimary)
                            Text(preference.isMandatory ? "Заавал — унтраах боломжгүй" : preference.kind.detail)
                                .font(AppTypography.footnote)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                    }
                    .tint(AppColors.primaryFill)
                    .disabled(preference.isMandatory)
                    .frame(minHeight: AppHitTarget.minimum)
                }
            } footer: {
                Text("Зээл, төлбөртэй холбоотой чухал мэдэгдлийг заавал илгээнэ. Түгжээтэй дэлгэц дээр дүн харагдахгүй.")
                    .font(AppTypography.footnote)
            }
            .listRowBackground(AppColors.surface)
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.background)
        .navigationTitle("Мэдэгдлийн тохиргоо")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(for preference: NotificationPreference) -> Binding<Bool> {
        Binding(
            get: { preference.isEnabled },
            set: { newValue in Task { await viewModel.setPreference(preference.kind, isEnabled: newValue) } })
    }
}

extension NotificationPreferenceKind {
    var title: String {
        switch self {
        case .paymentReminders:   "Төлөлтийн сануулга"
        case .applicationUpdates: "Зээлийн хүсэлтийн төлөв"
        case .transactionAlerts:  "Гүйлгээ, олголт"
        case .serviceNews:        "Үйлчилгээний мэдээ"
        case .marketing:          "Урамшуулал, санал"
        }
    }

    var detail: String {
        switch self {
        case .paymentReminders:   "Төлөх өдрөөс өмнө сануулна"
        case .applicationUpdates: "Хүсэлтийн шийдвэр, нэмэлт мэдээлэл"
        case .transactionAlerts:  "Төлбөр, олголтын баталгаажуулалт"
        case .serviceNews:        "Шинэ боломж, засвар үйлчилгээ"
        case .marketing:          "Шинэ бүтээгдэхүүн, урамшууллын санал"
        }
    }
}

// MARK: - Legal document (FR-175)

struct LegalDocumentView: View {
    let document: LegalDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text(document.title)
                    .font(AppTypography.pageTitle)
                    .foregroundStyle(AppColors.textPrimary)
                Text("Хувилбар \(document.version) · Хүчин төгөлдөр: \(LegalDate.format(document.effectiveDate))")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                Text(document.summary)
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Label("Баримт бичгийн бүрэн эхийг удахгүй энд үзэх боломжтой болно.", systemImage: "info.circle")
                    .font(AppTypography.footnote)
                    .foregroundStyle(AppColors.info.text)
                    .padding(AppSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.info.tint, in: AppRadius.shape(AppRadius.lg))
            }
            .textSelection(.enabled)
            .padding(AppSpacing.screenMargin)
        }
        .background(AppColors.background)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum LegalDate {
    /// "2026 оны 1-р сарын 1" — built from components; `mn_MN` renders Roman-numeral months.
    static func format(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0) оны \(c.month ?? 0)-р сарын \(c.day ?? 0)"
    }
}

#Preview("Devices") {
    let model = ProfileViewModel(repository: MockProfileRepository(latency: .zero), biometrics: .fixed(.unavailable))
    NavigationStack { DevicesView(viewModel: model) }
        .task { await model.load() }
        .profileAlerts(model)
}
