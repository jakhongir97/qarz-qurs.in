import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Home and Balance List ViewModel Behavior")
@MainActor
struct HomeBalanceViewModelTests {
    @Test("fetchRecentObligations merges pay and receive balances and updates stats from global totals")
    func testFetchRecentObligationsMergesBalancesAndUpdatesStats() async throws {
        let stub = HomeBalanceHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            query: ["type": "pay", "page": "1"],
            jsonObject: balancesPayload(
                type: .pay,
                totals: [
                    "pay": 400,
                    "receive": 900,
                    "selected_currency_code": "eur",
                    "global_totals_by_view_currency": [
                        "eur": ["pay": 400, "receive": 900, "balance": 500]
                    ],
                    "global_balances_by_currency": [
                        ["currency_code": "eur", "pay": 400, "receive": 900, "balance": 500]
                    ]
                ],
                items: [
                    balanceItemPayload(
                        obligationId: 10,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 110,
                        amount: 400,
                        createdAt: "2026-03-01T09:00:00Z"
                    )
                ]
            )
        )
        await stub.enqueue(
            statusCode: 200,
            query: ["type": "receive", "page": "1"],
            jsonObject: balancesPayload(
                type: .receive,
                totals: [
                    "pay": 400,
                    "receive": 900,
                    "selected_currency_code": "eur",
                    "global_totals_by_view_currency": [
                        "eur": ["pay": 400, "receive": 900, "balance": 500]
                    ],
                    "global_balances_by_currency": [
                        ["currency_code": "eur", "pay": 400, "receive": 900, "balance": 500]
                    ]
                ],
                items: [
                    balanceItemPayload(
                        obligationId: 20,
                        type: .receive,
                        sourceType: .expense,
                        sourceId: 220,
                        amount: 900,
                        createdAt: "2026-03-02T12:00:00Z"
                    )
                ]
            )
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)
        let viewModel = HomeViewModel(balancesRepository: repository)

        await viewModel.fetchRecentObligations(limit: 6, forceRefresh: true)

        #expect(viewModel.isLoadingActivity == false)
        #expect(viewModel.activityErrorMessage == nil)
        #expect(viewModel.obligations.map(\.id) == [500_000_020, 10])
        #expect(viewModel.balanceItem(for: 500_000_020)?.obligationId == 20)
        #expect(viewModel.balanceItem(for: 10)?.obligationId == 10)
        #expect(viewModel.stats.totalPay == 400)
        #expect(viewModel.stats.totalReceive == 900)
        #expect(viewModel.stats.totalBalance == 500)
        #expect(viewModel.stats.selectedCurrencyCode == "EUR")
        #expect(viewModel.stats.totalBalanceCurrencyCode == "EUR")
        #expect(viewModel.stats.totalBalanceDisplayMinorUnits == 500)
        #expect(viewModel.stats.overallByViewCurrency == ["EUR": 500])

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        let requestTypes = Set(requests.compactMap { request -> String? in
            guard let url = request.url else { return nil }
            return queryValue("type", in: queryItems(from: url))
        })
        #expect(requestTypes == ["pay", "receive"])
    }

    @Test("updateStats filters zero currencies and uses backend-selected display currency")
    func testUpdateStatsUsesBackendCurrencyAndFiltersZeroValues() {
        let viewModel = HomeViewModel(balancesRepository: MeBalancesRepository(cacheTTL: 60))
        let currentUser = User(
            id: 7,
            phone: nil,
            firstName: "Ali",
            lastName: "Valiyev",
            role: nil,
            status: nil,
            currentPay: 500,
            currentReceive: 1_200,
            currentPayByCurrency: ["eur": 500, "uzs": 0],
            currentReceiveByCurrency: ["eur": 1_200, "usd": 0],
            overallByViewCurrency: ["eur": 700],
            selectedCurrencyCode: "eur"
        )

        viewModel.updateStats(currentUser: currentUser)

        #expect(viewModel.stats.totalPay == 500)
        #expect(viewModel.stats.totalReceive == 1_200)
        #expect(viewModel.stats.totalBalance == 700)
        #expect(viewModel.stats.payByCurrency == ["EUR": 500])
        #expect(viewModel.stats.receiveByCurrency == ["EUR": 1_200])
        #expect(viewModel.stats.overallByViewCurrency == ["EUR": 700])
        #expect(viewModel.stats.selectedCurrencyCode == "EUR")
        #expect(viewModel.stats.totalBalanceCurrencyCode == "EUR")
        #expect(viewModel.stats.totalBalanceDisplayMinorUnits == 700)
    }

    @Test("balance list paginates via repository then API client and stops after duplicate-only append")
    func testBalanceListPaginationAndDuplicateStop() async throws {
        let stub = HomeBalanceHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            query: ["type": "pay", "page": "1", "per_page": "20"],
            jsonObject: balancesPayload(
                type: .pay,
                totals: ["pay": 1_000, "receive": 0],
                items: [
                    balanceItemPayload(
                        obligationId: 31,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 331,
                        amount: 300,
                        createdAt: "2026-03-01T10:00:00Z"
                    ),
                    balanceItemPayload(
                        obligationId: 32,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 332,
                        amount: 700,
                        createdAt: "2026-03-03T10:00:00Z"
                    )
                ],
                currentPage: 1,
                lastPage: 3,
                hasMorePages: true
            )
        )
        await stub.enqueue(
            statusCode: 200,
            query: ["type": "pay", "page": "2", "per_page": "20"],
            jsonObject: balancesPayload(
                type: .pay,
                totals: ["pay": 1_000, "receive": 0],
                items: [
                    balanceItemPayload(
                        obligationId: 31,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 331,
                        amount: 300,
                        createdAt: "2026-03-01T10:00:00Z"
                    )
                ],
                currentPage: 2,
                lastPage: 3,
                hasMorePages: true
            )
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)
        let viewModel = BalanceListViewModel(
            type: .pay,
            apiClient: apiClient,
            balancesRepository: repository
        )

        await viewModel.load(forceRefresh: true)
        #expect(viewModel.items.map(\.obligationId) == [32, 31])
        #expect(viewModel.totals.pay == 1_000)

        let lastVisibleId = try #require(viewModel.items.last?.id)
        await viewModel.loadMoreIfNeeded(
            currentItemID: lastVisibleId,
            lastVisibleItemID: lastVisibleId
        )
        await viewModel.loadMoreIfNeeded(
            currentItemID: lastVisibleId,
            lastVisibleItemID: lastVisibleId
        )

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.items.map(\.obligationId) == [32, 31])

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        #expect(queryValue("page", in: queryItems(from: try #require(requests[0].url))) == "1")
        #expect(queryValue("page", in: queryItems(from: try #require(requests[1].url))) == "2")
    }

    @Test("balance list suppresses transient cancellation errors")
    func testBalanceListSuppressesCancellationErrors() async {
        let cancelledClient = APIClient { _ in
            throw URLError(.cancelled)
        }
        let repository = MeBalancesRepository(apiClient: cancelledClient, cacheTTL: 60)
        let viewModel = BalanceListViewModel(
            type: .receive,
            apiClient: cancelledClient,
            balancesRepository: repository
        )

        await viewModel.load(forceRefresh: true)

        #expect(viewModel.isLoading == false)
        #expect(viewModel.isLoadingMore == false)
        #expect(viewModel.items.isEmpty)
        #expect(viewModel.errorMessage == nil)
    }

    private func balancesPayload(
        type: BalanceType,
        totals: [String: Any],
        items: [[String: Any]],
        currentPage: Int = 1,
        lastPage: Int = 1,
        hasMorePages: Bool = false
    ) -> [String: Any] {
        [
            "data": [
                "type": type.rawValue,
                "totals": totals,
                "items": items,
                "items_count": items.count,
                "pagination": [
                    "current_page": currentPage,
                    "per_page": 20,
                    "last_page": lastPage,
                    "has_more_pages": hasMorePages
                ]
            ]
        ]
    }

    private func balanceItemPayload(
        obligationId: Int,
        type: BalanceType,
        sourceType: ObligationSourceType,
        sourceId: Int,
        amount: Int,
        createdAt: String
    ) -> [String: Any] {
        [
            "obligation_id": obligationId,
            "type": type.rawValue,
            "source_type": sourceType.rawValue,
            "source_id": sourceId,
            "amount": amount,
            "remaining_amount": amount,
            "currency_code": "USD",
            "created_at": createdAt
        ]
    }

    private func queryItems(from url: URL) -> [URLQueryItem] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    }

    private func queryValue(_ name: String, in items: [URLQueryItem]) -> String? {
        items.first(where: { $0.name == name })?.value
    }
}

private actor HomeBalanceHTTPStub {
    private struct StubbedResponse {
        let query: [String: String]
        let statusCode: Int
        let jsonObject: Any
    }

    private var queue: [StubbedResponse] = []
    private var requests: [URLRequest] = []

    func enqueue(statusCode: Int, query: [String: String], jsonObject: Any) {
        queue.append(StubbedResponse(query: query, statusCode: statusCode, jsonObject: jsonObject))
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let requestQuery = URLComponents(url: request.url ?? URL(string: "http://localhost")!, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        let requestQueryMap = Dictionary(uniqueKeysWithValues: requestQuery.map { ($0.name, $0.value ?? "") })

        let responseIndex = queue.firstIndex { stub in
            stub.query.allSatisfy { key, value in
                requestQueryMap[key] == value
            }
        }

        let response = responseIndex.map { queue.remove(at: $0) }
            ?? StubbedResponse(
                query: [:],
                statusCode: 500,
                jsonObject: ["message": "missing_stub_response"]
            )

        let payload = try JSONSerialization.data(withJSONObject: response.jsonObject)
        let url = request.url ?? URL(string: "http://localhost:8000/api/fallback")!
        let urlResponse = try #require(
            HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )
        )

        return (payload, urlResponse)
    }

    func capturedRequests() -> [URLRequest] {
        requests
    }
}
