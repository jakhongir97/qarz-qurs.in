import Foundation
import SwiftUI

@MainActor
final class BalanceListViewModel: ObservableObject {
    @Published var items: [MeBalanceItem] = []
    @Published var totals: MeBalanceTotals = .init(pay: 0, receive: 0)
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?

    private let type: BalanceType
    private let apiClient: APIClient
    private let balancesRepository: MeBalancesRepository
    private let pageSize = 20
    private var nextPage = 1
    private var hasMorePages = true

    init(
        type: BalanceType,
        apiClient: APIClient = .shared,
        balancesRepository: MeBalancesRepository = .shared
    ) {
        self.type = type
        self.apiClient = apiClient
        self.balancesRepository = balancesRepository
    }

    private func isTransientCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }

        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled {
            return true
        }

        if case APIError.serverError(let message) = error,
           message.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "cancelled" {
            return true
        }

        return error.localizedDescription
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == "cancelled"
    }

    func load(forceRefresh: Bool = false) async {
        // Also bail while a loadMore is in flight: resetPagination() must not run concurrently
        // with an outstanding page append, or the resumed loadMore drops a page of balance rows.
        if isLoading || isLoadingMore { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            if forceRefresh || items.isEmpty {
                resetPagination()
            }

            let data = try await fetchPage(page: 1, forceRefresh: forceRefresh)
            totals = data.totals
            items = sortedItems(data.items)
            hasMorePages = PaginationSupport.resolveHasMoreForBalances(
                pagination: data.pagination,
                totalCount: data.itemsCount,
                fetchedCount: data.items.count,
                loadedCount: items.count,
                pageSize: pageSize
            )
            nextPage = 2
        } catch {
            if isTransientCancellation(error) {
                // Pull-to-refresh and view lifecycle can cancel in-flight tasks; don't surface as an error.
                return
            }

            if let apiError = error as? APIError, let description = apiError.errorDescription {
                errorMessage = description
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    func loadMoreIfNeeded(currentItemID: String, lastVisibleItemID: String?) async {
        guard let lastVisibleItemID, currentItemID == lastVisibleItemID else { return }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore, hasMorePages else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }

        do {
            let page = nextPage
            let data = try await fetchPage(page: page, forceRefresh: false)
            totals = data.totals

            var merged = items
            let appendedCount = PaginationSupport.appendUnique(data.items, to: &merged)
            items = sortedItems(merged)
            let resolvedAppendedCount = appendedCount

            var resolvedHasMore = PaginationSupport.resolveHasMoreForBalances(
                pagination: data.pagination,
                totalCount: data.itemsCount,
                fetchedCount: data.items.count,
                loadedCount: items.count,
                pageSize: pageSize
            )
            if page > 1, resolvedAppendedCount == 0 {
                resolvedHasMore = false
            }
            hasMorePages = resolvedHasMore
            nextPage = page + 1
        } catch {
            if isTransientCancellation(error) { return }
            if let apiError = error as? APIError, let description = apiError.errorDescription {
                errorMessage = description
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func resetPagination() {
        items = []
        nextPage = 1
        hasMorePages = true
    }

    private func fetchPage(page: Int, forceRefresh: Bool) async throws -> MeBalancesData {
        if page == 1 {
            let result = await balancesRepository.fetch(
                type: type,
                forceRefresh: forceRefresh,
                page: 1,
                perPage: pageSize
            )
            switch result {
            case .success(let data):
                return data
            case .failure(let error):
                throw error
            }
        }

        let response: APIResponse<MeBalancesData> = try await apiClient.request(
            .meBalances(type: type, page: page, perPage: pageSize)
        )
        return response.data
    }

    private func sortedItems(_ source: [MeBalanceItem]) -> [MeBalanceItem] {
        source
            .enumerated()
            .sorted { lhs, rhs in
                let leftDate = DateParser.parse(lhs.element.createdAt)
                let rightDate = DateParser.parse(rhs.element.createdAt)
                switch (leftDate, rightDate) {
                case let (.some(left), .some(right)):
                    if left != right { return left > right }
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    break
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}
