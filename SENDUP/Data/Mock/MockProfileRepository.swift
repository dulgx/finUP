import Foundation

/// Outcome a Phase 07 mock repository returns. Used by previews and tests to review
/// loaded, empty, and failure states.
enum MockFeatureOutcome: String, CaseIterable, Sendable {
    case loaded
    case empty
    case failure
}

/// In-memory profile backend. Mutations (device sign-out, preferences) persist for the
/// lifetime of the instance so reloads reflect them.
actor MockProfileRepository: ProfileRepository {
    private let outcome: MockFeatureOutcome
    private let latency: Duration
    private var snapshot: ProfileSnapshot
    /// When true, every mutation fails — for reviewing error alerts.
    private let failMutations: Bool

    init(outcome: MockFeatureOutcome = .loaded, latency: Duration = .milliseconds(500),
         failMutations: Bool = false, now: Date = .now) {
        self.outcome = outcome
        self.latency = latency
        self.failMutations = failMutations
        self.snapshot = Self.fixture(now: now, emptyDevices: outcome == .empty)
    }

    static let loadError = RepositoryError(
        message: "Профайлын мэдээллийг ачаалж чадсангүй. Түр хүлээгээд дахин оролдоно уу.",
        reference: "SND-PRF-4A1C")
    static let mutationError = RepositoryError(
        message: "Үйлдлийг гүйцэтгэж чадсангүй. Дахин оролдоно уу.",
        reference: "SND-PRF-9E07")

    func loadProfile() async throws -> ProfileSnapshot {
        try await Task.sleep(for: latency)
        if outcome == .failure { throw Self.loadError }
        return snapshot
    }

    func signOutDevice(id: TrustedDevice.ID) async throws {
        try await Task.sleep(for: latency)
        if failMutations { throw Self.mutationError }
        snapshot.devices.removeAll { $0.id == id && !$0.isCurrent }
    }

    func updateNotificationPreference(_ kind: NotificationPreferenceKind, isEnabled: Bool) async throws {
        try await Task.sleep(for: latency / 2)
        if failMutations { throw Self.mutationError }
        guard let index = snapshot.notificationPreferences.firstIndex(where: { $0.kind == kind }),
              !snapshot.notificationPreferences[index].isMandatory else { return }
        snapshot.notificationPreferences[index].isEnabled = isEnabled
    }

    func requestContactChange(_ kind: ContactChangeKind) async throws -> String {
        try await Task.sleep(for: latency)
        if failMutations { throw Self.mutationError }
        return kind == .phone ? "SND-CHG-1042" : "SND-CHG-1043"
    }

    func signOut() async throws {
        try await Task.sleep(for: latency)
        if failMutations { throw Self.mutationError }
    }

    // MARK: Fixtures

    static func fixture(now: Date = .now, emptyDevices: Bool = false) -> ProfileSnapshot {
        let profile = CustomerProfile(
            id: "cust-1", lastName: "Болд", firstName: "Бат", phone: "99112233",
            email: "bat.bold@example.mn", registerNumberMasked: "УБ••••••12",
            address: "Улаанбаатар, Сүхбаатар дүүрэг, 1-р хороо", verification: .verified)

        var devices = [
            TrustedDevice(id: "dev-current", name: "Батын iPhone", model: "iPhone 17 Pro",
                          lastActiveAt: now, location: "Улаанбаатар", isCurrent: true),
        ]
        if !emptyDevices {
            devices += [
                TrustedDevice(id: "dev-ipad", name: "iPad", model: "iPad Air",
                              lastActiveAt: now.addingTimeInterval(-86_400 * 3), location: "Улаанбаатар",
                              isCurrent: false),
                TrustedDevice(id: "dev-old", name: "Хуучин утас", model: "iPhone 13",
                              lastActiveAt: now.addingTimeInterval(-86_400 * 40), location: "Дархан",
                              isCurrent: false),
            ]
        }

        let preferences: [NotificationPreference] = [
            .init(kind: .paymentReminders, isEnabled: true, isMandatory: true),
            .init(kind: .applicationUpdates, isEnabled: true, isMandatory: true),
            .init(kind: .transactionAlerts, isEnabled: true, isMandatory: true),
            .init(kind: .serviceNews, isEnabled: true, isMandatory: false),
            .init(kind: .marketing, isEnabled: false, isMandatory: false),
        ]

        let effective = Date(timeIntervalSince1970: 1_767_225_600) // 2026-01-01
        let documents = [
            LegalDocument(id: "terms", title: "Үйлчилгээний нөхцөл", version: "1.0", effectiveDate: effective,
                          summary: "SENDUP аппликейшнийг ашиглах ерөнхий нөхцөл, талуудын эрх үүрэг."),
            LegalDocument(id: "privacy", title: "Нууцлалын бодлого", version: "1.0", effectiveDate: effective,
                          summary: "Бид таны хувийн мэдээллийг хэрхэн цуглуулж, ашиглаж, хамгаалдаг тухай."),
            LegalDocument(id: "consent", title: "Зээлийн мэдээллийн сангаас лавлагаа авах зөвшөөрөл",
                          version: "1.0", effectiveDate: effective,
                          summary: "Зээлийн шийдвэр гаргахад таны зээлийн түүхийг шалгах зөвшөөрөл."),
            LegalDocument(id: "fees", title: "Хүү, шимтгэлийн жагсаалт", version: "2026.1", effectiveDate: effective,
                          summary: "Зээлийн бүтээгдэхүүн тус бүрийн хүү, шимтгэл, алдангийн нөхцөл."),
        ]

        return ProfileSnapshot(profile: profile, devices: devices,
                               notificationPreferences: preferences, legalDocuments: documents)
    }
}
