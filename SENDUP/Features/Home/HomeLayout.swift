import Foundation

// Which cards Home shows, derived purely from the backend snapshot.
// Spec: design-system.md §7 (Module: Home), Part II §20 A–D, FR-115, FR-123.

/// The dominant card at the top of Home. Exactly one per screen (§4.5).
enum HomeHero: Hashable, Sendable {
    /// Highest priority: money is owed and late (Part II §20C).
    case overdue(Loan, OverdueInfo)
    case activeLoan(Loan)
    case application(ApplicationSummary)
    /// Most recent loan is closed and nothing else is in progress (§20D).
    case completed(Loan)
    /// No loan, no application (§20A).
    case newCustomer(Eligibility?)
}

struct HomeLayout: Hashable, Sendable {
    let hero: HomeHero
    /// Application card below the hero, when an application exists but is not the hero.
    let showsApplicationCard: Bool
    /// Product discovery / promotional content. Never shown while overdue (§20C, FR-123).
    let showsProducts: Bool
    let showsActivity: Bool

    var isOverdue: Bool { if case .overdue = hero { true } else { false } }

    static func make(from snapshot: DashboardSnapshot) -> HomeLayout {
        let openLoans = snapshot.loans.filter { $0.status != .closed }
        let application = snapshot.application.flatMap { $0.isInProgress ? $0 : nil }

        let hero: HomeHero
        if let loan = openLoans.first(where: { $0.overdue != nil }), let overdue = loan.overdue {
            hero = .overdue(loan, overdue)
        } else if let loan = openLoans.first {
            hero = .activeLoan(loan)
        } else if let application {
            hero = .application(application)
        } else if let closed = snapshot.loans.first(where: { $0.status == .closed }) {
            hero = .completed(closed)
        } else {
            hero = .newCustomer(snapshot.eligibility)
        }

        let isOverdue = if case .overdue = hero { true } else { false }
        let heroIsApplication = if case .application = hero { true } else { false }

        return HomeLayout(
            hero: hero,
            showsApplicationCard: application != nil && !heroIsApplication,
            showsProducts: !isOverdue && openLoans.isEmpty && !snapshot.products.isEmpty,
            showsActivity: !snapshot.recentActivity.isEmpty
        )
    }
}

extension ApplicationSummary {
    /// Still moving through the pipeline — worth surfacing on Home.
    var isInProgress: Bool {
        switch status {
        case .draft, .informationRequired, .submitted, .verificationPending,
             .underReview, .approved, .disbursing, .failed:
            true
        case .rejected, .offerExpired, .cancelled, .disbursed, .unknown:
            false
        }
    }
}

/// "9 хоног үлдсэн" / "Өнөөдөр" / "3 хоног хэтэрсэн" — counted in calendar days.
enum DueCountdown {
    nonisolated static func text(dueDate: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: dueDate)).day ?? 0
        switch days {
        case 0:        return "Өнөөдөр"
        case 1:        return "Маргааш"
        case 2...:     return "\(days) хоног үлдсэн"
        default:       return "\(-days) хоног хэтэрсэн"
        }
    }

    /// "12-р сарын 15"
    nonisolated static func dateText(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 0)-р сарын \(c.day ?? 0)"
    }
}
