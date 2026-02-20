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
    private let pageSize = 40
    private let maxPages = 20

    init(pairId: Int) {
        self.pairId = pairId
        observeRealtimeScopeUpdates()
    }

    func fetchPairDetails() async {
        if isLoading { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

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
            collectedErrors.append(readableMessage(for: error))
        }

        switch await expensesResult {
        case .success(let fetchedExpenses):
            expenses = fetchedExpenses
        case .failure(let error):
            collectedErrors.append(readableMessage(for: error))
        }

        switch await debtsResult {
        case .success(let fetchedDebts):
            debts = fetchedDebts
        case .failure(let error):
            collectedErrors.append(readableMessage(for: error))
        }

        switch await dueResult {
        case .success(let dueEnvelope):
            dueSummary = dueEnvelope.data
        case .failure(let error):
            collectedErrors.append(readableMessage(for: error))
        }

        errorMessage = collectedErrors.first
    }

    private func observeRealtimeScopeUpdates() {
        let pairId = self.pairId

        realtimeScopeUpdatedCancellable = NotificationCenter.default
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { event in
                event.scopeType == .pair && event.scopeId == pairId
            }
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.fetchPairDetails()
                }
            }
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
            let appendedCount = appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page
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
            let appendedCount = appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func appendUnique<Item: Identifiable>(
        _ incoming: [Item],
        to target: inout [Item],
        seenIDs: inout Set<Item.ID>
    ) -> Int where Item.ID: Hashable {
        var appended = 0
        for item in incoming where seenIDs.insert(item.id).inserted {
            target.append(item)
            appended += 1
        }
        return appended
    }

    private func resolveHasMore(
        pagination: APIPagination?,
        fetchedCount: Int,
        appendedCount: Int,
        page: Int
    ) -> Bool {
        if let pagination {
            return pagination.hasMorePages
        }
        if page > 1, appendedCount == 0 {
            return false
        }
        return fetchedCount >= pageSize && fetchedCount > 0
    }

    private func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
