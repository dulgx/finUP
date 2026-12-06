import Foundation

/// Profile, security, and preference data (FR §13: Customer, Sessions, Preferences).
/// Failures are `RepositoryError` with a support reference.
protocol ProfileRepository: Sendable {
    func loadProfile() async throws -> ProfileSnapshot
    /// Revokes the session on another device. The current device cannot be signed out here.
    func signOutDevice(id: TrustedDevice.ID) async throws
    func updateNotificationPreference(_ kind: NotificationPreferenceKind, isEnabled: Bool) async throws
    /// Starts a verified phone/email change (FR-173). Returns a request reference.
    func requestContactChange(_ kind: ContactChangeKind) async throws -> String
    /// Ends the session on this device.
    func signOut() async throws
}
