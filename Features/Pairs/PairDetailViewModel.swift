import Foundation
import Combine

@MainActor
class PairDetailViewModel: ObservableObject {
    @Published var pair: Pair?
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var dueSummary: PairDueSummary?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let pairId: Int
    private var realtimeScopeUpdatedCancellable: AnyCancellable?
    private var realtimeRefreshTask: Task<Void, Never>?
    private var isFetchingDetails = false
    private var hasQueuedDetailsRefresh = false
    let realtimeRefreshDebounceNanoseconds: UInt64
    var onRealtimeRefreshOverride: ((ScopeUpdatedEvent) async -> Void)?
    private let pageSize = 40
    private let maxPages = 20

    init(
        pairId: Int,
        realtimeRefreshDebounceNanoseconds: UInt64 = 300_000_000
    ) {
        self.pairId = pairId
        self.realtimeRefreshDebounceNanoseconds = realtimeRefreshDebounceNanoseconds
        observeRealtimeScopeUpdates()
    }

    deinit {
        realtimeRefreshTask?.cancel()
    }

    func fetchPairDetails() async {
        if isFetchingDetails {
            hasQueuedDetailsRefresh = true
            return
        }

        repeat {
            hasQueuedDetailsRefresh = false
            isFetchingDetails = true
            isLoading = true
            errorMessage = nil

            async let pairResult: Result<PairEnvelope, Error> = requestResult {
                try await APIClient.shared.request(.pair(id: self.pairId))
            }
            async let expensesResult: Result<[Expense], Error> = requestResult {
                try await self.fetchAllPairExpenses()
            }
            async let debtsResult: Result<[Debt], Error> = requestResult {
                try await self.fetchAllPairDebts()
            }
            async let dueResult: Result<APIResponse<PairDueSummary>, Error> = requestResult {
                try await APIClient.shared.request(.pairDue(pairId: self.pairId))
            }

            var collectedErrors: [String] = []

            switch await pairResult {
            case .success(let pairEnvelope):
                pair = pairEnvelope.pair
            case .failure(let error):
                collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
            }

            switch await expensesResult {
            case .success(let fetchedExpenses):
                expenses = fetchedExpenses
            case .failure(let error):
                collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
            }

            switch await debtsResult {
            case .success(let fetchedDebts):
                debts = fetchedDebts
            case .failure(let error):
                collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
            }

            switch await dueResult {
            case .success(let dueEnvelope):
                dueSummary = dueEnvelope.data
            case .failure(let error):
                collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
            }

            errorMessage = collectedErrors.first
            isLoading = false
            isFetchingDetails = false
        } while hasQueuedDetailsRefresh
    }

    private func observeRealtimeScopeUpdates() {
        let pairId = self.pairId

        realtimeScopeUpdatedCancellable = NotificationCenter.default
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { event in
                event.scopeType == .pair && event.scopeId == pairId
            }
            .sink { [weak self] event in
                self?.scheduleRealtimeRefresh(for: event)
            }
    }

    private func scheduleRealtimeRefresh(for event: ScopeUpdatedEvent) {
        realtimeRefreshTask?.cancel()
        realtimeRefreshTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await Task.sleep(nanoseconds: realtimeRefreshDebounceNanoseconds)
            } catch {
                return
            }
            if Task.isCancelled { return }
            if let onRealtimeRefreshOverride {
                await onRealtimeRefreshOverride(event)
                return
            }
            await refreshForRealtimeEvent(event)
        }
    }

    private func refreshForRealtimeEvent(_ event: ScopeUpdatedEvent) async {
        switch Self.refreshPlan(for: event.entityType) {
        case .pairExpensesDue:
            async let pairTask: Bool = refreshPairSnapshot()
            async let expensesTask: Bool = refreshExpensesSnapshot()
            async let dueTask: Bool = refreshDueSummarySnapshot()
            _ = await (pairTask, expensesTask, dueTask)
        case .pairDebtsDue:
            async let pairTask: Bool = refreshPairSnapshot()
            async let debtsTask: Bool = refreshDebtsSnapshot()
            async let dueTask: Bool = refreshDueSummarySnapshot()
            _ = await (pairTask, debtsTask, dueTask)
        case .pairAndDue:
            async let pairTask: Bool = refreshPairSnapshot()
            async let dueTask: Bool = refreshDueSummarySnapshot()
            _ = await (pairTask, dueTask)
        case .fullReload:
            await fetchPairDetails()
        }
    }

    private func refreshPairSnapshot() async -> Bool {
        do {
            let pairEnvelope: PairEnvelope = try await APIClient.shared.request(.pair(id: pairId))
            pair = pairEnvelope.pair
            return true
        } catch {
            print("Failed to refresh pair snapshot: \(error)")
            return false
        }
    }

    private func refreshExpensesSnapshot() async -> Bool {
        do {
            expenses = try await fetchAllPairExpenses()
            return true
        } catch {
            print("Failed to refresh pair expenses: \(error)")
            return false
        }
    }

    private func refreshDebtsSnapshot() async -> Bool {
        do {
            debts = try await fetchAllPairDebts()
            return true
        } catch {
            print("Failed to refresh pair debts: \(error)")
            return false
        }
    }

    private func refreshDueSummarySnapshot() async -> Bool {
        do {
            let dueEnvelope: APIResponse<PairDueSummary> = try await APIClient.shared.request(.pairDue(pairId: pairId))
            dueSummary = dueEnvelope.data
            return true
        } catch {
            print("Failed to refresh pair due summary: \(error)")
            return false
        }
    }

    enum RealtimeRefreshPlan: Equatable {
        case pairExpensesDue
        case pairDebtsDue
        case pairAndDue
        case fullReload
    }

    static func refreshPlan(for rawEntityType: String?) -> RealtimeRefreshPlan {
        guard let rawEntityType else { return .fullReload }
        let normalized = rawEntityType
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !normalized.isEmpty else { return .fullReload }

        if normalized.contains("expense") {
            return .pairExpensesDue
        }
        if normalized.contains("debt") {
            return .pairDebtsDue
        }
        if normalized.contains("payment")
            || normalized.contains("pay")
            || normalized.contains("obligation")
            || normalized.contains("settlement") {
            return .pairAndDue
        }
        if normalized.contains("pair") {
            return .pairAndDue
        }
        return .fullReload
    }

    private func requestResult<T>(
        _ operation: @escaping () async throws -> T
    ) async -> Result<T, Error> {
        do {
            return .success(try await operation())
        } catch {
            return .failure(error)
        }
    }

    private func fetchAllPairExpenses() async throws -> [Expense] {
        var merged: [Expense] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: ExpenseListResponse = try await APIClient.shared.request(
                .listPairExpenses(pairId: pairId, page: page, perPage: pageSize)
            )
            let appendedCount = PaginationSupport.appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = PaginationSupport.resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page,
                pageSize: pageSize
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func fetchAllPairDebts() async throws -> [Debt] {
        var merged: [Debt] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: DebtListResponse = try await APIClient.shared.request(
                .listPairDebts(pairId: pairId, page: page, perPage: pageSize)
            )
            let appendedCount = PaginationSupport.appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = PaginationSupport.resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page,
                pageSize: pageSize
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

}
