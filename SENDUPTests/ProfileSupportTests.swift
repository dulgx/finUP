import Foundation
import Testing
@testable import SENDUP

// Phase 07 — profile, notifications, support.

private let ulaanbaatar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
    return calendar
}()

/// 2026-12-06 14:00 in Ulaanbaatar.
private let fixedNow: Date = ulaanbaatar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 14))!

private func notification(_ id: String, _ date: Date, read: Bool = false) -> AppNotification {
    AppNotification(id: id, category: .system, title: id, body: "", date: date, isRead: read)
}

// MARK: - Phone masking

@Suite("PhoneMasking")
struct PhoneMaskingTests {
    @Test("8-digit Mongolian number keeps first two and last two digits")
    func national() {
        #expect(PhoneMasking.masked("99112233") == "+976 99•• ••33")
    }

    @Test("Country code and separators are normalised", arguments: [
        "+976 9911 2233", "976-99-11-22-33", "97699112233", " 9911 2233 ",
    ])
    func normalised(_ raw: String) {
        #expect(PhoneMasking.masked(raw) == "+976 99•• ••33")
    }

    @Test("Unknown formats reveal at most the last two digits, never the whole number")
    func unknownFormats() {
        #expect(PhoneMasking.masked("") == "")
        #expect(PhoneMasking.masked("12") == "••")
        #expect(PhoneMasking.masked("123") == "••3")
        #expect(PhoneMasking.masked("1234567") == "•••••67")
        #expect(PhoneMasking.masked("abc") == "")
    }
}

// MARK: - Notification inbox

@Suite("NotificationInbox")
struct NotificationInboxTests {
    @Test("Groups into Өнөөдөр / Өчигдөр / Өмнөх around local midnight")
    func grouping() {
        let startOfToday = ulaanbaatar.startOfDay(for: fixedNow)
        let items = [
            notification("today-midnight", startOfToday),
            notification("yesterday-late", startOfToday.addingTimeInterval(-1)),
            notification("yesterday-start", startOfToday.addingTimeInterval(-86_400)),
            notification("earlier", startOfToday.addingTimeInterval(-86_401)),
            notification("today-now", fixedNow),
        ]
        let groups = NotificationInbox.groups(items, now: fixedNow, calendar: ulaanbaatar)
        #expect(groups.map(\.period) == [.today, .yesterday, .earlier])
        #expect(groups[0].items.map(\.id) == ["today-now", "today-midnight"])
        #expect(groups[1].items.map(\.id) == ["yesterday-late", "yesterday-start"])
        #expect(groups[2].items.map(\.id) == ["earlier"])
    }

    @Test("Empty buckets are omitted; future dates count as today")
    func emptyAndFuture() {
        let groups = NotificationInbox.groups(
            [notification("future", fixedNow.addingTimeInterval(3_600)),
             notification("old", fixedNow.addingTimeInterval(-86_400 * 30))],
            now: fixedNow, calendar: ulaanbaatar)
        #expect(groups.map(\.period) == [.today, .earlier])
        #expect(NotificationInbox.groups([], now: fixedNow, calendar: ulaanbaatar).isEmpty)
    }

    @Test("Unread count, mark one, mark all")
    func readState() {
        let items = [notification("a", fixedNow), notification("b", fixedNow, read: true),
                     notification("c", fixedNow)]
        #expect(NotificationInbox.unreadCount(items) == 2)
        let one = NotificationInbox.marking("a", read: true, in: items)
        #expect(NotificationInbox.unreadCount(one) == 1)
        #expect(one.first { $0.id == "c" }?.isRead == false)
        #expect(NotificationInbox.unreadCount(NotificationInbox.markingAllRead(items)) == 0)
    }

    @Test("Mock fixtures cover every category except unknown and stay in today when just after midnight")
    func fixtures() {
        let justAfterMidnight = ulaanbaatar.startOfDay(for: fixedNow).addingTimeInterval(60)
        let items = MockNotificationRepository.fixtures(now: justAfterMidnight, calendar: ulaanbaatar)
        let categories = Set(items.map(\.category))
        #expect(categories == Set(NotificationCategory.allCases).subtracting([.unknown]))
        let groups = NotificationInbox.groups(items, now: justAfterMidnight, calendar: ulaanbaatar)
        #expect(groups.first?.period == .today)
        #expect(groups.first?.items.count == 2)
    }

    @Test("Unknown category from the API decodes to .unknown")
    func forwardCompatible() throws {
        let decoded = try JSONDecoder().decode([NotificationCategory].self,
                                               from: Data(#"["payment_reminder","promo_v2"]"#.utf8))
        #expect(decoded == [.paymentReminder, .unknown])
    }
}

// MARK: - FAQ search

@Suite("FAQSearch — Mongolian Cyrillic")
struct FAQSearchTests {
    private let items = MockSupportRepository.faq

    @Test("Case-insensitive")
    func caseInsensitive() {
        let upper = FAQSearch.filter(items, query: "ЗЭЭЛИЙН ШИЙДВЭР")
        let lower = FAQSearch.filter(items, query: "зээлийн шийдвэр")
        #expect(!upper.isEmpty)
        #expect(upper == lower)
    }

    @Test("ө/ү fold to о/у so Russian-layout typing still matches")
    func mongolianLetters() {
        #expect(FAQSearch.normalize("Төлөлт Үнэмлэх") == "тололт унэмлэх")
        let typed = FAQSearch.filter(items, query: "толбор")   // "төлбөр" without ө
        let proper = FAQSearch.filter(items, query: "төлбөр")
        #expect(!proper.isEmpty)
        #expect(typed == proper)
        #expect(!FAQSearch.filter(items, query: "унэмлэх").isEmpty) // "үнэмлэх"
    }

    @Test("ё and й fold to е and и")
    func diacritics() {
        #expect(FAQSearch.normalize("Ёс зүй") == "ес зуи")
        #expect(FAQSearch.filter(items, query: "ес зуин").map(\.id) == ["f-10"])
    }

    @Test("Every word must match; question matches rank first")
    func multiWordRanking() {
        let results = FAQSearch.filter(items, query: "утас солих")
        #expect(results.first?.id == "f-7")
        #expect(FAQSearch.filter(items, query: "утас биткойн").isEmpty)
    }

    @Test("Empty or whitespace query returns everything in original order")
    func emptyQuery() {
        #expect(FAQSearch.filter(items, query: "") == items)
        #expect(FAQSearch.filter(items, query: "   ") == items)
        #expect(FAQSearch.tokens(" ,  ").isEmpty)
    }
}

// MARK: - Complaint validation

@Suite("ComplaintValidation")
struct ComplaintValidationTests {
    private var valid: ComplaintDraft {
        ComplaintDraft(category: .payment, subject: "Төлбөр давхар",
                       description: "Өчигдөр төлбөр хоёр удаа хасагдсан байна, шалгана уу.")
    }

    @Test("Valid draft has no issues")
    func validDraft() {
        #expect(ComplaintValidation.issues(valid).isEmpty)
        #expect(ComplaintValidation.isValid(valid))
    }

    @Test("Empty draft reports every field")
    func emptyDraft() {
        #expect(Set(ComplaintValidation.issues(ComplaintDraft()).keys) == Set(ComplaintField.allCases))
    }

    @Test("Whitespace does not count toward minimum length")
    func whitespace() {
        var draft = valid
        draft.subject = "   a   "
        draft.description = String(repeating: " ", count: 50) + "богино" + "\n\n\n"
        let issues = ComplaintValidation.issues(draft)
        #expect(issues[.subject] != nil)
        #expect(issues[.description] != nil)
    }

    @Test("Length limits and boundaries")
    func limits() {
        var draft = valid
        draft.description = String(repeating: "а", count: ComplaintValidation.descriptionMinimum)
        #expect(ComplaintValidation.issues(draft)[.description] == nil)
        draft.description = String(repeating: "а", count: ComplaintValidation.descriptionMinimum - 1)
        #expect(ComplaintValidation.issues(draft)[.description] != nil)
        draft.description = String(repeating: "а", count: ComplaintValidation.descriptionLimit)
        #expect(ComplaintValidation.issues(draft)[.description] == nil)
        draft.description = String(repeating: "а", count: ComplaintValidation.descriptionLimit + 1)
        #expect(ComplaintValidation.issues(draft)[.description] != nil)
        draft = valid
        draft.subject = String(repeating: "б", count: ComplaintValidation.subjectLimit + 1)
        #expect(ComplaintValidation.issues(draft)[.subject] != nil)
    }

    @Test("Counter and clamping")
    func counter() {
        #expect(ComplaintValidation.remaining("") == ComplaintValidation.descriptionLimit)
        #expect(ComplaintValidation.remaining("өө") == ComplaintValidation.descriptionLimit - 2)
        #expect(ComplaintValidation.clamped("abcdef", to: 3) == "abc")
        #expect(ComplaintValidation.clamped("ab", to: 3) == "ab")
    }
}

// MARK: - View models

@Suite("Phase 07 view models")
@MainActor
struct ProfileSupportViewModelTests {
    @Test("Notifications: load, unread count, mark all read persists in the repository")
    func notificationsMarkAll() async throws {
        let repository = MockNotificationRepository(latency: .zero, now: fixedNow, calendar: ulaanbaatar)
        let model = NotificationsViewModel(repository: repository, permissionClient: .fixed(.authorized),
                                           calendar: ulaanbaatar, now: { fixedNow })
        await model.load()
        #expect(model.phase == .loaded)
        #expect(model.unreadCount == 3)
        await model.markAllRead()
        #expect(model.unreadCount == 0)
        let stored = try await repository.loadNotifications()
        #expect(NotificationInbox.unreadCount(stored) == 0)
    }

    @Test("Notifications: failed mark-all reverts and reports an error")
    func notificationsMarkAllFailure() async {
        let model = NotificationsViewModel(
            repository: MockNotificationRepository(latency: .zero, failMutations: true, now: fixedNow),
            permissionClient: .fixed(.authorized))
        await model.load()
        let before = model.unreadCount
        await model.markAllRead()
        #expect(model.unreadCount == before)
        #expect(model.actionError == MockNotificationRepository.mutationError)
    }

    @Test("Notifications: load failure and empty inbox")
    func notificationsStates() async {
        let failing = NotificationsViewModel(repository: MockNotificationRepository(outcome: .failure, latency: .zero),
                                             permissionClient: .fixed(.authorized))
        await failing.load()
        #expect(failing.phase == .failed(MockNotificationRepository.loadError))

        let empty = NotificationsViewModel(repository: MockNotificationRepository(outcome: .empty, latency: .zero),
                                           permissionClient: .fixed(.authorized))
        await empty.load()
        #expect(empty.phase == .loaded)
        #expect(empty.groups.isEmpty)
    }

    @Test("Notifications: permission prompt only when push can still be enabled")
    func permission() async {
        let model = NotificationsViewModel(repository: MockNotificationRepository(latency: .zero),
                                           permissionClient: .fixed(.notDetermined))
        #expect(model.permission == .unknown)  // nothing is checked or requested in init
        await model.refreshPermission()
        #expect(model.permission.needsPrompt)
        #expect(NotificationPermission.denied.needsPrompt)
        #expect(!NotificationPermission.authorized.needsPrompt)
    }

    @Test("Complaint: invalid draft is not sent; valid draft returns a reference; retries are idempotent")
    func complaintSubmission() async throws {
        let repository = MockSupportRepository(latency: .zero, now: fixedNow)
        let model = ComplaintFormViewModel(repository: repository, idempotencyKey: "key-1")
        await model.submit()
        #expect(model.submittedTicket == nil)
        #expect(model.visibleIssue(.category) != nil)

        model.setCategory(.payment)
        model.setSubject("Төлбөр давхар хасагдсан")
        model.setDescription(String(repeating: "т", count: 2_000))
        #expect(model.draft.description.count == ComplaintValidation.descriptionLimit)
        await model.submit()
        let ticket = try #require(model.submittedTicket)
        #expect(ticket.reference.hasPrefix("GM-2026-"))
        #expect(ticket.status == .received)

        let again = try await repository.submitComplaint(model.draft, idempotencyKey: "key-1")
        #expect(again == ticket)
        let tickets = try await repository.loadTickets()
        #expect(tickets.filter { $0.reference == ticket.reference }.count == 1)
    }

    @Test("Complaint: submission failure keeps the draft and surfaces a reference")
    func complaintFailure() async {
        let model = ComplaintFormViewModel(repository: MockSupportRepository(latency: .zero, failSubmissions: true))
        model.setCategory(.other)
        model.setSubject("Асуулт")
        model.setDescription("Энэ бол туршилтын дэлгэрэнгүй тайлбар юм.")
        await model.submit()
        #expect(model.submittedTicket == nil)
        #expect(model.submitError == MockSupportRepository.submitError)
        #expect(model.draft.subject == "Асуулт")
    }

    @Test("Profile: device sign-out removes only other devices")
    func deviceSignOut() async {
        let model = ProfileViewModel(repository: MockProfileRepository(latency: .zero, now: fixedNow),
                                     biometrics: .fixed(.unavailable))
        await model.load()
        #expect(model.otherDevices.count == 2)
        await model.signOutDevice("dev-current")
        #expect(model.snapshot?.devices.contains { $0.isCurrent } == true)
        await model.signOutDevice("dev-ipad")
        #expect(model.otherDevices.map(\.id) == ["dev-old"])
        #expect(model.notice != nil)
    }

    @Test("Profile: mandatory preferences can't be turned off; optional failure reverts")
    func preferences() async {
        let model = ProfileViewModel(repository: MockProfileRepository(latency: .zero), biometrics: .fixed(.unavailable))
        await model.load()
        await model.setPreference(.paymentReminders, isEnabled: false)
        #expect(model.snapshot?.notificationPreferences.first { $0.kind == .paymentReminders }?.isEnabled == true)
        await model.setPreference(.marketing, isEnabled: true)
        #expect(model.snapshot?.notificationPreferences.first { $0.kind == .marketing }?.isEnabled == true)

        let failing = ProfileViewModel(repository: MockProfileRepository(latency: .zero, failMutations: true),
                                       biometrics: .fixed(.unavailable))
        await failing.load()
        await failing.setPreference(.serviceNews, isEnabled: false)
        #expect(failing.snapshot?.notificationPreferences.first { $0.kind == .serviceNews }?.isEnabled == true)
        #expect(failing.actionError != nil)
    }

    @Test("Profile: biometrics turn on only after a successful check")
    func biometrics() async {
        let ok = ProfileViewModel(repository: MockProfileRepository(latency: .zero),
                                  biometrics: .fixed(.available(.faceID), succeeds: true))
        ok.refreshBiometricAvailability()
        #expect(await ok.biometricToggleResult(enable: true))
        #expect(await ok.biometricToggleResult(enable: false) == false)

        let cancelled = ProfileViewModel(repository: MockProfileRepository(latency: .zero),
                                         biometrics: .fixed(.available(.faceID), succeeds: false))
        cancelled.refreshBiometricAvailability()
        #expect(await cancelled.biometricToggleResult(enable: true) == false)

        let notEnrolled = ProfileViewModel(repository: MockProfileRepository(latency: .zero),
                                           biometrics: .fixed(.notEnrolled(.faceID)))
        notEnrolled.refreshBiometricAvailability()
        #expect(await notEnrolled.biometricToggleResult(enable: true) == false)
    }

    @Test("Profile: load failure shows the repository reference")
    func profileFailure() async {
        let model = ProfileViewModel(repository: MockProfileRepository(outcome: .failure, latency: .zero),
                                     biometrics: .fixed(.unavailable))
        await model.load()
        #expect(model.phase == .failed(MockProfileRepository.loadError))
    }

    @Test("Support loader: failure then retry")
    func loader() async {
        let failing = SupportLoader { try await MockSupportRepository(outcome: .failure, latency: .zero).loadFAQ() }
        await failing.load()
        guard case .failed = failing.phase else { Issue.record("expected failure"); return }

        let ok = SupportLoader { try await MockSupportRepository(latency: .zero).loadFAQ() }
        await ok.load()
        #expect(ok.value?.count == MockSupportRepository.faq.count)
    }
}

@Suite("Profile helpers")
struct ProfileHelperTests {
    @Test("Initials and full name follow Mongolian order")
    func names() {
        let profile = MockProfileRepository.fixture().profile
        #expect(profile.fullName == "Болд Бат")
        #expect(profile.initials == "ББ")
    }

    @Test("Legal date avoids Roman-numeral months")
    func legalDate() {
        let date = ulaanbaatar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!
        #expect(LegalDate.format(date, calendar: ulaanbaatar) == "2026 оны 1-р сарын 1")
    }
}
