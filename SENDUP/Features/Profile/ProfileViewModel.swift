import Foundation
import LocalAuthentication
import Observation

/// Local (per-device) profile preferences. Discreet mode uses `AppStorageKey.hideBalances`.
enum ProfileStorageKey {
    /// FR-177: biometric sign-in on this device.
    static let biometricSignIn = "profile.biometricSignInEnabled"
}

// MARK: - Biometrics (FR-177)

enum BiometricKind: Sendable, Equatable {
    case faceID, touchID, opticID

    var title: String {
        switch self {
        case .faceID:  "Face ID"
        case .touchID: "Touch ID"
        case .opticID: "Optic ID"
        }
    }

    var systemImage: String {
        switch self {
        case .faceID:  "faceid"
        case .touchID: "touchid"
        case .opticID: "opticid"
        }
    }
}

enum BiometricAvailability: Sendable, Equatable {
    case available(BiometricKind)
    /// Hardware exists but nothing is enrolled in iOS Settings.
    case notEnrolled(BiometricKind?)
    case unavailable

    var kind: BiometricKind? {
        switch self {
        case .available(let kind): kind
        case .notEnrolled(let kind): kind
        case .unavailable: nil
        }
    }
}

/// Wraps `LAContext` so view models stay testable. Contexts never leave the closures,
/// which keeps Swift 6 isolation clean.
struct BiometricClient: Sendable {
    var availability: @Sendable () -> BiometricAvailability
    var authenticate: @Sendable (_ reason: String) async -> Bool

    static let system = BiometricClient(
        availability: {
            let context = LAContext()
            var error: NSError?
            let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            let kind: BiometricKind? = switch context.biometryType {
            case .faceID: .faceID
            case .touchID: .touchID
            case .opticID: .opticID
            default: nil
            }
            // Evaluating Face ID without NSFaceIDUsageDescription terminates the app,
            // so treat a missing key as unavailable instead of crashing.
            if kind == .faceID, Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") == nil {
                return .unavailable
            }
            if canEvaluate, let kind { return .available(kind) }
            if error?.code == LAError.biometryNotEnrolled.rawValue { return .notEnrolled(kind) }
            return .unavailable
        },
        authenticate: { reason in
            let context = LAContext()
            context.localizedCancelTitle = "Болих"
            do {
                return try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                        localizedReason: reason)
            } catch {
                return false
            }
        })

    static func fixed(_ availability: BiometricAvailability, succeeds: Bool = true) -> BiometricClient {
        BiometricClient(availability: { availability }, authenticate: { _ in succeeds })
    }
}

// MARK: - View model

@MainActor
@Observable
final class ProfileViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(RepositoryError)
    }

    private(set) var phase: Phase = .loading
    private(set) var snapshot: ProfileSnapshot?
    private(set) var isRetrying = false
    private(set) var pendingDeviceIDs: Set<TrustedDevice.ID> = []
    private(set) var pendingContactChange: ContactChangeKind?
    private(set) var isSigningOut = false
    private(set) var biometricAvailability: BiometricAvailability = .unavailable
    /// Failure of a user action (alert).
    var actionError: RepositoryError?
    /// Confirmation of a completed request (alert), e.g. a contact-change reference.
    var notice: String?

    private let repository: any ProfileRepository
    private let biometrics: BiometricClient

    init(repository: any ProfileRepository, biometrics: BiometricClient = .system) {
        self.repository = repository
        self.biometrics = biometrics
    }

    var otherDevices: [TrustedDevice] { snapshot?.devices.filter { !$0.isCurrent } ?? [] }

    // MARK: Loading

    func load() async {
        refreshBiometricAvailability()
        if phase == .loaded { return }
        phase = .loading
        await fetch()
    }

    func refresh() async { await fetch() }

    func retry() async {
        isRetrying = true
        defer { isRetrying = false }
        await fetch()
    }

    private func fetch() async {
        do {
            snapshot = try await repository.loadProfile()
            phase = .loaded
        } catch is CancellationError {
        } catch {
            if phase == .loaded { return }
            phase = .failed(Self.repositoryError(error))
        }
    }

    // MARK: Devices

    func signOutDevice(_ id: TrustedDevice.ID) async {
        guard let device = snapshot?.devices.first(where: { $0.id == id }), !device.isCurrent,
              !pendingDeviceIDs.contains(id) else { return }
        pendingDeviceIDs.insert(id)
        defer { pendingDeviceIDs.remove(id) }
        do {
            try await repository.signOutDevice(id: id)
            snapshot?.devices.removeAll { $0.id == id }
            notice = "«\(device.name)» төхөөрөмжөөс гаргалаа."
        } catch {
            actionError = Self.repositoryError(error)
        }
    }

    // MARK: Notification preferences (FR-170)

    /// Optimistic toggle; reverts and shows an alert if the server rejects it.
    func setPreference(_ kind: NotificationPreferenceKind, isEnabled: Bool) async {
        guard let index = snapshot?.notificationPreferences.firstIndex(where: { $0.kind == kind }),
              snapshot?.notificationPreferences[index].isMandatory == false,
              snapshot?.notificationPreferences[index].isEnabled != isEnabled else { return }
        snapshot?.notificationPreferences[index].isEnabled = isEnabled
        do {
            try await repository.updateNotificationPreference(kind, isEnabled: isEnabled)
        } catch {
            if let i = snapshot?.notificationPreferences.firstIndex(where: { $0.kind == kind }) {
                snapshot?.notificationPreferences[i].isEnabled = !isEnabled
            }
            actionError = Self.repositoryError(error)
        }
    }

    // MARK: Contact change (FR-173)

    func requestContactChange(_ kind: ContactChangeKind) async {
        guard pendingContactChange == nil else { return }
        pendingContactChange = kind
        defer { pendingContactChange = nil }
        do {
            let reference = try await repository.requestContactChange(kind)
            notice = "Хүсэлт бүртгэгдлээ. Баталгаажуулах код илгээх үед бид танд мэдэгдэнэ.\nЛавлах дугаар: \(reference)"
        } catch {
            actionError = Self.repositoryError(error)
        }
    }

    // MARK: Biometrics (FR-177)

    func refreshBiometricAvailability() {
        biometricAvailability = biometrics.availability()
    }

    /// Turning biometrics on requires a successful biometric check first.
    /// Returns the value the toggle should take.
    func biometricToggleResult(enable: Bool) async -> Bool {
        guard enable else { return false }
        guard case .available(let kind) = biometricAvailability else { return false }
        return await biometrics.authenticate("\(kind.title)-ээр SENDUP-д нэвтрэхийг идэвхжүүлэх")
    }

    // MARK: Sign out

    /// Returns true when the session ended and the shell should show sign-in.
    func signOut() async -> Bool {
        guard !isSigningOut else { return false }
        isSigningOut = true
        defer { isSigningOut = false }
        do {
            try await repository.signOut()
            return true
        } catch {
            actionError = Self.repositoryError(error)
            return false
        }
    }

    private static func repositoryError(_ error: any Error) -> RepositoryError {
        error as? RepositoryError ?? RepositoryError(message: "Тодорхойгүй алдаа гарлаа.", reference: "SND-UNKNOWN")
    }
}
