import Foundation
import Observation

/// Where the app is in the sign-in lifecycle. `AppRootView` shows one screen per phase.
enum SessionPhase: Hashable, Sendable {
    /// First launch: intro slides (FR-004).
    case onboarding
    /// No session on this device: phone + OTP (FR-010 … FR-015).
    case signedOut
    /// A session exists but the app is locked: passcode or Face ID (FR-019, FR-178).
    case locked
    case unlocked
}

enum UnlockResult: Hashable, Sendable {
    case unlocked
    case wrongPasscode(attemptsRemaining: Int)
    /// Too many wrong passcodes, or the server rejected the session: back to OTP.
    case signedOut
}

/// Owns the stored session, the passcode, and the lock state.
///
/// Storage: session + passcode in the Keychain (NFR-002); the onboarding flag in UserDefaults.
/// The Keychain survives deleting the app, so on the first launch after a (re)install the old
/// credentials are wiped — otherwise a reinstall would silently restore someone's session.
@MainActor
@Observable
final class SessionStore {
    private(set) var phase: SessionPhase
    private(set) var session: AuthSession?
    private(set) var isUnlocking = false

    /// Inactivity in the background after which the app locks again (FR-178).
    let autoLockAfter: TimeInterval
    private var backgroundedAt: Date?

    private let auth: any AuthRepository
    private let secure: any SecureStore
    private let defaults: UserDefaults
    private let now: @Sendable () -> Date

    enum Key {
        static let session = "session"
        static let passcode = "passcode"
        static let hasLaunched = "auth.hasLaunched"
        static let hasSeenOnboarding = "auth.hasSeenOnboarding"
    }

    init(auth: any AuthRepository, secure: any SecureStore = KeychainStore(),
         defaults: UserDefaults = .standard, autoLockAfter: TimeInterval = 60,
         now: @escaping @Sendable () -> Date = { .now }) {
        self.auth = auth
        self.secure = secure
        self.defaults = defaults
        self.autoLockAfter = autoLockAfter
        self.now = now

        if !defaults.bool(forKey: Key.hasLaunched) {
            secure.set(nil, for: Key.session)
            secure.set(nil, for: Key.passcode)
            defaults.set(true, forKey: Key.hasLaunched)
        }
        let stored = secure.value(AuthSession.self, for: Key.session)
        let hasPasscode = secure.data(for: Key.passcode) != nil
        if let stored, hasPasscode {
            session = stored
            phase = .locked
        } else {
            // A session without a passcode means setup was interrupted: start sign-in again.
            secure.set(nil, for: Key.session)
            phase = defaults.bool(forKey: Key.hasSeenOnboarding) ? .signedOut : .onboarding
        }
    }

    var customerFirstName: String? { session?.customerFirstName }

    // MARK: Onboarding

    func finishOnboarding() {
        defaults.set(true, forKey: Key.hasSeenOnboarding)
        phase = .signedOut
    }

    // MARK: Sign in

    /// Called by the sign-in flow once OTP, consents and passcode are done.
    func completeSignIn(_ session: AuthSession, passcode: String) {
        secure.setValue(session, for: Key.session)
        secure.setValue(PasscodeRecord.make(passcode), for: Key.passcode)
        defaults.set(true, forKey: Key.hasSeenOnboarding)
        self.session = session
        phase = .unlocked
    }

    // MARK: Lock / unlock

    func unlock(passcode: String) async -> UnlockResult {
        guard phase == .locked, var record = secure.value(PasscodeRecord.self, for: Key.passcode) else {
            return .signedOut
        }
        guard record.matches(passcode) else {
            record.failedAttempts += 1
            if record.attemptsRemaining == 0 {
                await signOut()
                return .signedOut
            }
            secure.setValue(record, for: Key.passcode)
            return .wrongPasscode(attemptsRemaining: record.attemptsRemaining)
        }
        if record.failedAttempts > 0 {
            record.failedAttempts = 0
            secure.setValue(record, for: Key.passcode)
        }
        return await openSession()
    }

    /// Face ID already succeeded (the caller ran the system prompt).
    func unlockWithBiometrics() async -> UnlockResult {
        guard phase == .locked else { return .signedOut }
        return await openSession()
    }

    /// An expired session is refreshed before unlocking; a rejected refresh means OTP again (FR-018).
    private func openSession() async -> UnlockResult {
        guard let current = session else { await signOut(); return .signedOut }
        guard current.isExpired(at: now()) else {
            phase = .unlocked
            return .unlocked
        }
        isUnlocking = true
        defer { isUnlocking = false }
        do {
            let renewed = try await auth.refresh(current)
            session = renewed
            secure.setValue(renewed, for: Key.session)
            phase = .unlocked
            return .unlocked
        } catch {
            await signOut()
            return .signedOut
        }
    }

    func lock() {
        guard phase == .unlocked else { return }
        phase = .locked
    }

    // MARK: Background auto-lock (FR-178)

    func didEnterBackground() {
        if phase == .unlocked { backgroundedAt = now() }
    }

    func willEnterForeground() {
        defer { backgroundedAt = nil }
        guard let backgroundedAt, now().timeIntervalSince(backgroundedAt) >= autoLockAfter else { return }
        lock()
    }

    // MARK: Sign out (FR-017)

    /// Clears local credentials first, then tells the server. A failed server call never keeps
    /// the customer signed in on this device.
    func signOut() async {
        let ending = session
        secure.set(nil, for: Key.session)
        secure.set(nil, for: Key.passcode)
        session = nil
        phase = .signedOut
        if let ending { try? await auth.signOut(ending) }
    }
}
