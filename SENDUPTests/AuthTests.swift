import Foundation
import Testing
@testable import SENDUP

@Suite("PhoneNumber — input and validation (FR-010)")
struct PhoneNumberTests {
    @Test("Sanitize keeps digits, drops +976, caps at 8")
    func sanitize() {
        #expect(PhoneNumber.sanitize("9911 2233") == "99112233")
        #expect(PhoneNumber.sanitize("+976 9911-2233") == "99112233")
        #expect(PhoneNumber.sanitize("991122334455") == "99112233")
    }

    @Test("Formatted in two groups of four")
    func formatted() {
        #expect(PhoneNumber.formatted("9911") == "9911")
        #expect(PhoneNumber.formatted("99112") == "9911 2")
        #expect(PhoneNumber.formatted("99112233") == "9911 2233")
    }

    @Test("Short and non-mobile numbers are rejected")
    func validation() {
        #expect(PhoneNumber.isSupportedMobile("99112233"))
        #expect(!PhoneNumber.isSupportedMobile("9911223"))
        #expect(!PhoneNumber.isSupportedMobile("11223344"))
    }
}

@Suite("Passcode — rules and storage")
struct PasscodeTests {
    @Test("Trivial passcodes are refused")
    func weakness() {
        #expect(Passcode.weaknessReason("1111") != nil)
        #expect(Passcode.weaknessReason("1234") != nil)
        #expect(Passcode.weaknessReason("4321") != nil)
        #expect(Passcode.weaknessReason("2580") == nil)
    }

    @Test("Record matches only the original passcode; salts differ")
    func record() {
        let a = PasscodeRecord.make("2580")
        let b = PasscodeRecord.make("2580")
        #expect(a.matches("2580"))
        #expect(!a.matches("2581"))
        #expect(a.salt != b.salt && a.hash != b.hash)
    }
}

@MainActor
@Suite("SessionStore — sign-in lifecycle")
struct SessionStoreTests {
    private func makeStore(secure: InMemorySecureStore = InMemorySecureStore(),
                           defaults: UserDefaults = Self.freshDefaults(),
                           now: @escaping @Sendable () -> Date = { .now }) -> SessionStore {
        SessionStore(auth: MockAuthRepository(latency: .zero), secure: secure, defaults: defaults,
                     autoLockAfter: 60, now: now)
    }

    static func freshDefaults() -> UserDefaults {
        let name = "auth.tests.\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    private func session(expiresIn: TimeInterval = 3600) -> AuthSession {
        AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .now.addingTimeInterval(expiresIn),
                    customerFirstName: "Бат", maskedPhone: "+976 99•• ••33", pendingConsents: [])
    }

    @Test("First launch shows onboarding, then sign-in")
    func firstLaunch() {
        let store = makeStore()
        #expect(store.phase == .onboarding)
        store.finishOnboarding()
        #expect(store.phase == .signedOut)
    }

    @Test("A stored session relaunches locked")
    func relaunchLocked() {
        let secure = InMemorySecureStore()
        let defaults = Self.freshDefaults()
        makeStore(secure: secure, defaults: defaults).completeSignIn(session(), passcode: "2580")
        #expect(makeStore(secure: secure, defaults: defaults).phase == .locked)
    }

    @Test("Keychain left over from a previous install is wiped on first launch")
    func reinstallWipesKeychain() {
        let secure = InMemorySecureStore()
        makeStore(secure: secure).completeSignIn(session(), passcode: "2580")
        // New UserDefaults = the app was deleted and installed again; the Keychain survived.
        let store = makeStore(secure: secure, defaults: Self.freshDefaults())
        #expect(store.phase == .onboarding)
        #expect(secure.data(for: SessionStore.Key.session) == nil)
    }

    @Test("Correct passcode unlocks; wrong ones count down and then sign out")
    func passcodeAttempts() async {
        let secure = InMemorySecureStore()
        let defaults = Self.freshDefaults()
        makeStore(secure: secure, defaults: defaults).completeSignIn(session(), passcode: "2580")

        let store = makeStore(secure: secure, defaults: defaults)
        #expect(await store.unlock(passcode: "0000") == .wrongPasscode(attemptsRemaining: 4))
        #expect(await store.unlock(passcode: "2580") == .unlocked)

        store.lock()
        for remaining in (1...4).reversed() {
            #expect(await store.unlock(passcode: "0000") == .wrongPasscode(attemptsRemaining: remaining))
        }
        #expect(await store.unlock(passcode: "0000") == .signedOut)
        #expect(store.phase == .signedOut)
        #expect(secure.data(for: SessionStore.Key.passcode) == nil)
    }

    @Test("Wrong-attempt count survives a relaunch")
    func attemptsPersist() async {
        let secure = InMemorySecureStore()
        let defaults = Self.freshDefaults()
        makeStore(secure: secure, defaults: defaults).completeSignIn(session(), passcode: "2580")
        _ = await makeStore(secure: secure, defaults: defaults).unlock(passcode: "0000")
        #expect(await makeStore(secure: secure, defaults: defaults).unlock(passcode: "0000")
                == .wrongPasscode(attemptsRemaining: 3))
    }

    @Test("Expired session is refreshed on unlock (FR-016)")
    func refreshOnUnlock() async {
        let store = makeStore()
        store.completeSignIn(session(expiresIn: -10), passcode: "2580")
        store.lock()
        #expect(await store.unlock(passcode: "2580") == .unlocked)
        #expect(store.session?.isExpired(at: .now) == false)
    }

    @Test("Locks after a minute in the background, not before (FR-178)")
    func autoLock() {
        nonisolated(unsafe) var clock = Date(timeIntervalSince1970: 1_000)
        let store = makeStore(now: { clock })
        store.completeSignIn(session(), passcode: "2580")

        store.didEnterBackground()
        clock += 30
        store.willEnterForeground()
        #expect(store.phase == .unlocked)

        store.didEnterBackground()
        clock += 61
        store.willEnterForeground()
        #expect(store.phase == .locked)
    }

    @Test("Sign out clears local credentials (FR-017)")
    func signOut() async {
        let secure = InMemorySecureStore()
        let store = makeStore(secure: secure)
        store.completeSignIn(session(), passcode: "2580")
        await store.signOut()
        #expect(store.phase == .signedOut)
        #expect(secure.data(for: SessionStore.Key.session) == nil)
        #expect(secure.data(for: SessionStore.Key.passcode) == nil)
    }
}

@MainActor
@Suite("SignInFlowModel — phone, code, consents, passcode")
struct SignInFlowTests {
    private func makeFlow() -> (SignInFlowModel, SessionStore) {
        let auth = MockAuthRepository(latency: .zero)
        let session = SessionStore(auth: auth, secure: InMemorySecureStore(),
                                   defaults: SessionStoreTests.freshDefaults())
        return (SignInFlowModel(auth: auth, session: session, biometrics: .fixed(.unavailable)), session)
    }

    @Test("New customer: code → consents → passcode → signed in (AC-01)")
    func newCustomer() async {
        let (flow, session) = makeFlow()
        flow.updatePhone("9500 1122")
        await flow.submitPhone()
        #expect(flow.path == [.code])
        #expect(flow.isNewCustomer)

        flow.updateCode(MockAuthRepository.validCode)
        await flow.submitCode()
        #expect(flow.path.last == .consents)
        #expect(flow.acceptedConsentIDs.isEmpty)   // never preselected (FR-034)

        await flow.submitConsents()
        #expect(flow.path.last == .consents)       // blocked until every consent is accepted
        flow.consents.forEach { flow.toggleConsent($0.id) }
        await flow.submitConsents()
        #expect(flow.path.last == .createPasscode)

        flow.enterNewPasscode("2580")
        flow.enterConfirmation("2580")
        #expect(session.phase == .unlocked)
    }

    @Test("Existing customer skips consents (FR-015)")
    func existingCustomer() async {
        let (flow, _) = makeFlow()
        flow.updatePhone(MockAuthRepository.existingPhone)
        await flow.submitPhone()
        #expect(!flow.isNewCustomer)
        flow.updateCode(MockAuthRepository.validCode)
        await flow.submitCode()
        #expect(flow.path.last == .createPasscode)
    }

    @Test("Wrong code never authenticates and counts down, then locks")
    func wrongCode() async {
        let (flow, session) = makeFlow()
        flow.updatePhone("9500 1122")
        await flow.submitPhone()
        flow.updateCode("000000")
        await flow.submitCode()
        #expect(flow.codeError != nil)
        #expect(flow.code.isEmpty)
        flow.updateCode("000000"); await flow.submitCode()
        flow.updateCode("000000"); await flow.submitCode()
        #expect(flow.codeFailure == .locked)
        #expect(session.phase != .unlocked)
    }

    @Test("Mismatched confirmation restarts passcode creation")
    func passcodeMismatch() async {
        let (flow, session) = makeFlow()
        flow.updatePhone(MockAuthRepository.existingPhone)
        await flow.submitPhone()
        flow.updateCode(MockAuthRepository.validCode)
        await flow.submitCode()
        flow.enterNewPasscode("2580")
        #expect(flow.path.last == .confirmPasscode)
        flow.enterConfirmation("2581")
        #expect(flow.path.last == .createPasscode)
        #expect(flow.passcodeError != nil)
        #expect(session.phase != .unlocked)
    }

    @Test("Resend limit shows on the phone step")
    func rateLimited() async {
        let (flow, _) = makeFlow()
        flow.updatePhone(MockAuthRepository.rateLimitedPhone)
        await flow.submitPhone()
        #expect(flow.path.isEmpty)
        #expect(flow.phoneError != nil)
    }
}
