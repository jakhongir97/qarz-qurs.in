import Foundation
import SwiftUI

@MainActor
final class BalanceListViewModel: ObservableObject {
    @Published var items: [MeBalanceItem] = []
    @Published var totals: MeBalanceTotals = .init(pay: 0, receive: 0)
    @Published var isLoading = false
    /// Never becomes true any more: `/me/balances` returns one capped page and has no
    /// second one to load. Kept only so `BalanceListView`'s incremental-load spinner
    /// still compiles until that call site is removed.
    @Published private(set) var isLoadingMore = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`. The sentence alone cannot say what
    /// the person may do next — contract §1 keys that off the HTTP status, so a 403
    /// must render no Retry and a 429 must count the server's own window down.
    @Published private(set) var errorPayload: APIErrorPayload?
    /// `items_count` as the backend reports it. This is NOT a grand total: the
    /// endpoint computes it as `count($items)` over the rows it just capped, so it
    /// equals the size of the single page we received. It is published because the
    /// summary badge should quote the server's own number rather than re-count the
    /// array, but nothing may present it as "of N".
    @Published private(set) var totalItemCount: Int?

    /// True when the response came back holding the whole `limit` we asked for. At
    /// that point the list may or may not be complete and the endpoint says nothing
    /// either way — so the screen must state that it is showing the first N rather
    /// than let the list end silently, and must not answer a search with "no matches"
    /// as though it had looked at everything.
    var isTruncatedAtRequestLimit: Bool {
        items.count >= requestedItemLimit
    }

    /// The `limit` this screen sends — the contract maximum, since there is no
    /// second page to fall back on.
    let requestedItemLimit = APIEndpoints.meBalancesMaxLimit

    private let type: BalanceType
    private let apiClient: APIClient
    private let balancesRepository: MeBalancesRepository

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

        // A cancellation used to be sniffed out of the flattened server sentence.
        // `.serverError` now carries a typed payload built only from a real HTTP
        // response, and a cancelled request never produces one — the cases above
        // are the whole story.

        return error.localizedDescription
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == "cancelled"
    }

    func load(forceRefresh: Bool = false) async {
        if isLoading { return }
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        defer { isLoading = false }

        do {
            // `items` is deliberately not cleared up front: doing so collapsed the
            // whole list into the loading card on every pull-to-refresh — the user
            // watched their financial data vanish and reappear.
            let data = try await fetchBalances(forceRefresh: forceRefresh)
            totals = data.totals
            items = sortedItems(data.items)
            totalItemCount = data.itemsCount ?? data.pagination?.total
        } catch {
            if isTransientCancellation(error) {
                // Pull-to-refresh and view lifecycle can cancel in-flight tasks; don't surface as an error.
                return
            }

            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
        }
    }

    /// Retired: `/me/balances` serves one capped page and accepts no cursor, so the
    /// "next page" this used to request was byte-for-byte the page already on screen.
    /// It only ever looked harmless because the de-duplicating append found nothing
    /// new and then switched itself off. The screen states its cap instead — see
    /// `isTruncatedAtRequestLimit`.
    func loadMoreIfNeeded(currentItemID: String, lastVisibleItemID: String?) async {}

    private func fetchBalances(forceRefresh: Bool) async throws -> MeBalancesData {
        let result = await balancesRepository.fetch(
            type: type,
            forceRefresh: forceRefresh
        )
        switch result {
        case .success(let data):
            return data
        case .failure(let error):
            throw error
        }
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
