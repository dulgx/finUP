import Foundation
import Observation

/// Account selection, confirmation, and status tracking (FR-108 … FR-113, AC-07).
@MainActor
@Observable
final class DisbursementViewModel {
    enum Phase: Equatable {
        case loadingAccounts
        case accountsFailed(RepositoryError)
        case selecting
        /// Request sent; waiting for the backend to create the disbursement.
        case submitting
        case tracking(Disbursement)
    }

    private(set) var phase: Phase = .loadingAccounts
    private(set) var accounts: [BankAccount] = []
    private(set) var selectedAccountID: String?
    /// Error from the start request, shown on the selection screen.
    private(set) var startError: RepositoryError?
    /// A status refresh failed. The last known status stays on screen — a network error is
    /// never presented as a failed disbursement (FR-112).
    private(set) var isStatusStale = false
    private(set) var isRetrying = false

    /// Reused for every retry of the same request so the backend can de-duplicate (FR-113).
    /// Replaced only after the backend has confirmed the previous attempt failed.
    private(set) var idempotencyKey: String

    private let repository: any OfferRepository
    let contractID: String
    let amount: Decimal
    private let pollInterval: Duration
    private let makeKey: @Sendable () -> String

    init(repository: any OfferRepository, contractID: String, amount: Decimal,
         pollInterval: Duration = .seconds(2),
         makeKey: @escaping @Sendable () -> String = { UUID().uuidString }) {
        self.repository = repository
        self.contractID = contractID
        self.amount = amount
        self.pollInterval = pollInterval
        self.makeKey = makeKey
        self.idempotencyKey = makeKey()
    }

    var eligibleAccounts: [BankAccount] { accounts.filter(\.isVerified) }
    var selectedAccount: BankAccount? { accounts.first { $0.id == selectedAccountID && $0.isVerified } }

    var disbursement: Disbursement? {
        if case .tracking(let disbursement) = phase { disbursement } else { nil }
    }

    // MARK: Accounts

    func loadAccounts() async {
        guard phase == .loadingAccounts || isAccountsFailed else { return }
        phase = .loadingAccounts
        do {
            accounts = try await repository.loadDisbursementAccounts()
            // Preselect only when there is exactly one eligible account; otherwise the customer chooses.
            if selectedAccountID == nil, eligibleAccounts.count == 1 {
                selectedAccountID = eligibleAccounts.first?.id
            }
            phase = .selecting
        } catch is CancellationError {
        } catch {
            phase = .accountsFailed(Self.repositoryError(error))
        }
    }

    func retryAccounts() async {
        isRetrying = true
        defer { isRetrying = false }
        await loadAccounts()
    }

    func select(_ account: BankAccount) {
        guard account.isVerified, phase == .selecting else { return }
        selectedAccountID = account.id
    }

    // MARK: Disbursement

    /// Sends the disbursement request. Safe to call again after a network error: the same
    /// idempotency key is reused, so the backend returns the existing disbursement.
    func confirm() async {
        guard phase == .selecting, let account = selectedAccount else { return }
        phase = .submitting
        startError = nil
        do {
            let disbursement = try await repository.startDisbursement(
                contractID: contractID, accountID: account.id, idempotencyKey: idempotencyKey)
            phase = .tracking(disbursement)
        } catch {
            startError = Self.repositoryError(error)
            phase = .selecting
        }
    }

    /// Polls until the backend reports a terminal state. Runs in the view's `.task`,
    /// so it stops when the screen goes away.
    func track() async {
        while let current = disbursement, !current.status.isTerminal {
            do {
                try await Task.sleep(for: pollInterval)
            } catch { return }
            await refreshStatus()
        }
    }

    func refreshStatus() async {
        guard let current = disbursement else { return }
        do {
            let updated = try await repository.disbursementStatus(id: current.id)
            isStatusStale = false
            phase = .tracking(updated)
        } catch is CancellationError {
        } catch {
            isStatusStale = true
        }
    }

    /// After a backend-confirmed failure that allows retry, start a fresh attempt.
    func retryAfterFailure() async {
        guard let current = disbursement, current.status == .failed, current.retryAllowed else { return }
        idempotencyKey = makeKey()
        selectedAccountID = current.account.id
        phase = .selecting
        await confirm()
    }

    /// Back to account selection after a failure (e.g. to choose another account).
    func changeAccount() {
        guard let current = disbursement, current.status == .failed, current.retryAllowed else { return }
        idempotencyKey = makeKey()
        phase = .selecting
    }

    private var isAccountsFailed: Bool {
        if case .accountsFailed = phase { true } else { false }
    }

    private static func repositoryError(_ error: any Error) -> RepositoryError {
        (error as? RepositoryError)
            ?? RepositoryError(message: "Тодорхойгүй алдаа гарлаа. Дахин оролдоно уу.", reference: "SND-UNKNOWN")
    }
}
