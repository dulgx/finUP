import Foundation
import Testing
@testable import SENDUP

@Suite("HomeLayout — which state Home shows")
struct HomeLayoutTests {
    private let now = Date(timeIntervalSince1970: 1_796_500_000)

    private func layout(_ scenario: MockScenario) throws -> HomeLayout {
        HomeLayout.make(from: try MockDashboardRepository(scenario: scenario, now: now).snapshot())
    }

    @Test("Each mock scenario maps to its hero")
    func scenarioHeroes() throws {
        guard case .newCustomer = try layout(.newCustomer).hero else { Issue.record("newCustomer"); return }
        guard case .application = try layout(.applicationPending).hero else { Issue.record("application"); return }
        guard case .activeLoan = try layout(.activeLoan).hero else { Issue.record("activeLoan"); return }
        guard case .overdue = try layout(.overdue).hero else { Issue.record("overdue"); return }
        guard case .completed = try layout(.completed).hero else { Issue.record("completed"); return }
    }

    @Test("Overdue hides product promotion (Part II §20C, FR-123)")
    func overdueHidesProducts() throws {
        #expect(try layout(.overdue).showsProducts == false)
    }

    @Test("New customers see products; active borrowers don't")
    func productsVisibility() throws {
        #expect(try layout(.newCustomer).showsProducts)
        #expect(try layout(.activeLoan).showsProducts == false)
    }

    @Test("Overdue outranks an in-progress application")
    func overdueBeatsApplication() throws {
        let base = try MockDashboardRepository(scenario: .overdue, now: now).snapshot()
        let app = try MockDashboardRepository(scenario: .applicationPending, now: now).snapshot().application
        let snapshot = DashboardSnapshot(customerFirstName: "Бат", loans: base.loans, application: app,
                                         eligibility: nil, products: base.products,
                                         recentActivity: base.recentActivity, asOf: now)
        let layout = HomeLayout.make(from: snapshot)
        guard case .overdue = layout.hero else { Issue.record("expected overdue hero"); return }
        #expect(layout.showsApplicationCard)
    }

    @Test("Finished applications are not surfaced on Home")
    func terminalApplicationsHidden() {
        for status in [ApplicationStatus.rejected, .cancelled, .offerExpired, .disbursed] {
            let app = ApplicationSummary(id: "a", reference: "R", productName: "P", requestedAmount: 1,
                                         termMonths: 1, status: status, updatedAt: now, nextStep: nil)
            #expect(!app.isInProgress, "\(status)")
        }
    }

    @Test("Mock schedule is internally consistent")
    func scheduleConsistency() throws {
        let loan = try MockDashboardRepository(scenario: .activeLoan, now: now).snapshot().loans[0]
        let principalSum = loan.schedule.reduce(Decimal(0)) { $0 + $1.principal }
        #expect(principalSum == loan.principal)
        #expect(loan.outstanding + loan.paidPrincipal == loan.principal)
        #expect(loan.nextInstallment?.status == .due)
        #expect((0...1).contains(loan.repaymentProgress))
    }
}

@Suite("DueCountdown")
struct DueCountdownTests {
    private let calendar = Calendar(identifier: .gregorian)
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 22))! }

    private func due(inDays days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 9))!)!
    }

    @Test("Counts calendar days, not 24-hour periods")
    func calendarDays() {
        #expect(DueCountdown.text(dueDate: due(inDays: 0), now: now, calendar: calendar) == "Өнөөдөр")
        #expect(DueCountdown.text(dueDate: due(inDays: 1), now: now, calendar: calendar) == "Маргааш")
        #expect(DueCountdown.text(dueDate: due(inDays: 9), now: now, calendar: calendar) == "9 хоног үлдсэн")
        #expect(DueCountdown.text(dueDate: due(inDays: -3), now: now, calendar: calendar) == "3 хоног хэтэрсэн")
    }

    @Test("Date text uses Mongolian month form")
    func dateText() {
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15))!
        #expect(DueCountdown.dateText(date, calendar: calendar) == "12-р сарын 15")
    }
}

@Suite("HomeViewModel")
@MainActor
struct HomeViewModelTests {
    /// Succeeds on the first call, fails afterwards.
    final class FlakyRepository: DashboardRepository, @unchecked Sendable {
        private var calls = 0
        func loadDashboard() async throws -> DashboardSnapshot {
            calls += 1
            if calls == 1 { return try MockDashboardRepository(scenario: .activeLoan).snapshot() }
            throw RepositoryError(message: "fail", reference: "X")
        }
    }

    @Test("Load reaches .loaded")
    func loads() async {
        let vm = HomeViewModel(repository: MockDashboardRepository(scenario: .activeLoan, latency: .zero))
        await vm.load()
        guard case .loaded = vm.phase else { Issue.record("expected loaded"); return }
    }

    @Test("Failure shows the error with its support reference")
    func failure() async {
        let vm = HomeViewModel(repository: MockDashboardRepository(scenario: .failure, latency: .zero))
        await vm.load()
        guard case .failed(let error) = vm.phase else { Issue.record("expected failed"); return }
        #expect(error.reference == "SND-7F3A-21C9")
    }

    @Test("A failed refresh keeps the data already on screen (FR-195)")
    func failedRefreshKeepsData() async {
        let vm = HomeViewModel(repository: FlakyRepository())
        await vm.load()
        await vm.refresh()
        guard case .loaded = vm.phase else { Issue.record("refresh failure wiped loaded data"); return }
    }
}

@Suite("Home refinements — progress figures, activity dates, overdue flag")
struct HomeRefinementTests {
    private let now = Date(timeIntervalSince1970: 1_796_500_000)

    private func activeLoan() throws -> Loan {
        let snapshot = try MockDashboardRepository(scenario: .activeLoan, now: now).snapshot()
        return try #require(snapshot.loans.first)
    }

    @Test("Paid + remaining installments always equal the schedule length")
    func installmentCountsAddUp() throws {
        let loan = try activeLoan()
        #expect(loan.paidInstallments + loan.remainingInstallments == loan.schedule.count)
        #expect(loan.paidInstallments == 4)
        #expect(loan.remainingInstallments == 8)
    }

    @Test("Paid principal share is rounded half-up to one decimal")
    func paidPrincipalPercent() throws {
        let loan = try activeLoan()
        // 3,333,332 / 10,000,000 = 33.33332 % → 33.3
        #expect(loan.paidPrincipalPercent == Decimal(string: "33.3"))
        #expect(PercentFormat.text(loan.paidPrincipalPercent) == "33.3%")
    }

    @Test("Activity dates are numeric yyyy.MM.dd regardless of locale")
    func numericActivityDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 7, hour: 9))!
        #expect(ActivityDateFormat.numeric(date, calendar: calendar) == "2026.11.07")
    }

    @Test("Only the overdue scenario reports isOverdue (gates product CTAs in the Зээл tab)")
    func overdueFlag() throws {
        // `.failure` throws instead of producing a snapshot.
        for scenario in MockScenario.allCases where scenario != .failure {
            let layout = HomeLayout.make(from: try MockDashboardRepository(scenario: scenario, now: now).snapshot())
            #expect(layout.isOverdue == (scenario == .overdue), "\(scenario)")
        }
    }
}

@Suite("Editorial — dateline")
struct DatelineTests {
    @Test("Weekday and month are built from components, never Roman numerals")
    func dateline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ulaanbaatar")!
        // 6 December 2026 is a Sunday.
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 10))!
        #expect(Dateline.text(date, calendar: calendar) == "Ням · 12-р сарын 6")
    }
}
