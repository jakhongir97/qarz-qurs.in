import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Groups and Pairs ViewModel Network Behavior")
@MainActor
struct GroupsAndPairsViewModelNetworkTests {
    @Test("fetchGroups paginates and deduplicates by group id")
    func testFetchGroupsPaginationAndDeduplication() async throws {
        GroupsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 1, "title": "Trip", "current_user_owes_sum": 1_000],
                    ["id": 2, "title": "Rent", "current_user_takes_sum": 2_000]
                ],
                "total": 3
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 2, "title": "Rent Duplicate", "current_user_takes_sum": 2_100],
                    ["id": 3, "title": "Food", "current_user_owes_sum": 500]
                ],
                "total": 3
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = GroupsViewModel(apiClient: apiClient)

        await viewModel.fetchGroups(forceRefresh: true)

        #expect(viewModel.groups.map(\.id) == [1, 2, 3])
        #expect(viewModel.balanceByGroupId[1]?.owes == 1_000)
        #expect(viewModel.balanceByGroupId[2]?.gets == 2_000)
        #expect(viewModel.balanceByGroupId[3]?.owes == 500)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        let firstQuery = queryItems(from: try #require(requests.first?.url))
        let secondQuery = queryItems(from: try #require(requests.last?.url))
        #expect(queryValue("page", in: firstQuery) == "1")
        #expect(queryValue("page", in: secondQuery) == "2")
        #expect(queryValue("per_page", in: firstQuery) == "40")
        #expect(queryValue("per_page", in: secondQuery) == "40")
    }

    @Test("fetchGroups hydrates missing balances from group detail endpoint")
    func testFetchGroupsHydratesMissingBalancesFromGroupDetails() async throws {
        GroupsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 41, "title": "Trip"]
                ],
                "total": 1
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    "id": 41,
                    "title": "Trip",
                    "current_user_obligations": [
                        "takes": "22.00",
                        "owes": "3.50",
                        "takes_by_currency": [
                            "usd": "22.00"
                        ],
                        "owes_by_currency": [
                            "uzs": 100_000
                        ]
                    ]
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = GroupsViewModel(apiClient: apiClient)

        await viewModel.fetchGroups(forceRefresh: true)

        let group = try #require(viewModel.groups.first)
        #expect(group.id == 41)
        #expect(group.currentUserTakesSum == 2_200)
        #expect(group.currentUserOwesSum == 350)
        #expect(group.currentUserTakesByCurrency?["USD"] == 2_200)
        #expect(group.currentUserOwesByCurrency?["UZS"] == 100_000)
        #expect(viewModel.balanceByGroupId[41]?.gets == 2_200)
        #expect(viewModel.balanceByGroupId[41]?.owes == 350)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        #expect(requests[0].url?.path == "/api/groups")
        #expect(requests[1].url?.path == "/api/groups/41")
    }

    @Test("fetchPairs paginates with API pagination metadata and deduplicates")
    func testFetchPairsPaginationAndDeduplication() async throws {
        PairsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 10, "current_user_owes_sum": 500]
                ],
                "pagination": [
                    "current_page": 1,
                    "per_page": 40,
                    "last_page": 2,
                    "has_more_pages": true
                ]
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 10, "current_user_owes_sum": 900],
                    ["id": 11, "current_user_takes_sum": 700]
                ],
                "pagination": [
                    "current_page": 2,
                    "per_page": 40,
                    "last_page": 2,
                    "has_more_pages": false
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PairsViewModel(apiClient: apiClient)

        await viewModel.fetchPairs(forceRefresh: true)

        #expect(viewModel.pairs.map(\.id) == [10, 11])
        #expect(viewModel.balanceByPairId[10]?.owes == 500)
        #expect(viewModel.balanceByPairId[11]?.gets == 700)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        let firstQuery = queryItems(from: try #require(requests.first?.url))
        let secondQuery = queryItems(from: try #require(requests.last?.url))
        #expect(queryValue("page", in: firstQuery) == "1")
        #expect(queryValue("page", in: secondQuery) == "2")
        #expect(queryValue("per_page", in: firstQuery) == "40")
        #expect(queryValue("per_page", in: secondQuery) == "40")
    }

    @Test("fetchPairs supports nested current user obligations payload")
    func testFetchPairsSupportsNestedCurrentUserObligations() async throws {
        PairsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 21,
                        "current_user_obligations": [
                            "takes": "15.50",
                            "owes": "3.00",
                            "takes_by_currency": [
                                "usd": "15.50"
                            ],
                            "owes_by_currency": [
                                "uzs": 10_000
                            ]
                        ]
                    ]
                ],
                "pagination": [
                    "current_page": 1,
                    "per_page": 40,
                    "last_page": 1,
                    "has_more_pages": false
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PairsViewModel(apiClient: apiClient)

        await viewModel.fetchPairs(forceRefresh: true)

        let pair = try #require(viewModel.pairs.first)
        #expect(pair.id == 21)
        #expect(pair.currentUserTakesSum == 1_550)
        #expect(pair.currentUserOwesSum == 300)
        #expect(pair.currentUserTakesByCurrency?["USD"] == 1_550)
        #expect(pair.currentUserOwesByCurrency?["UZS"] == 10_000)
        #expect(viewModel.balanceByPairId[21]?.gets == 1_550)
        #expect(viewModel.balanceByPairId[21]?.owes == 300)
    }

    @Test("fetchPairs hydrates missing balances from pair detail endpoint")
    func testFetchPairsHydratesMissingBalancesFromPairDetails() async throws {
        PairsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 31]
                ],
                "pagination": [
                    "current_page": 1,
                    "per_page": 40,
                    "last_page": 1,
                    "has_more_pages": false
                ]
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "pair": [
                    "id": 31,
                    "current_user_takes_by_currency": [
                        "usd": 220_000
                    ],
                    "current_user_owes_by_currency": [
                        "uzs": 150_000_000
                    ]
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PairsViewModel(apiClient: apiClient)

        await viewModel.fetchPairs(forceRefresh: true)

        let pair = try #require(viewModel.pairs.first)
        #expect(pair.id == 31)
        #expect(pair.currentUserTakesByCurrency?["USD"] == 220_000)
        #expect(pair.currentUserOwesByCurrency?["UZS"] == 150_000_000)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        #expect(requests[0].url?.path == "/api/pairs")
        #expect(requests[1].url?.path == "/api/pairs/31")
    }

    @Test("createPair uses injected API client and pair-with endpoint")
    func testCreatePairUsesInjectedAPIClient() async throws {
        PairsViewModel.clearCache()

        let stub = ListViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "pair": [
                    "id": 99,
                    "user_min_id": 10,
                    "user_max_id": 44
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PairsViewModel(apiClient: apiClient)

        let created = await viewModel.createPair(with: 44)

        #expect(created?.id == 99)
        #expect(viewModel.pairs.first?.id == 99)
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/pairs/with/44")
    }

    @Test("groups cache is scoped by injected session token")
    func testGroupsCacheScopedByInjectedSessionToken() async throws {
        GroupsViewModel.clearCache()

        let firstStub = ListViewModelHTTPStub()
        await firstStub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 1, "title": "Trip", "current_user_owes_sum": 1_000]
                ],
                "total": 1
            ]
        )
        let firstTokenStore = ListViewModelTokenStoreStub(token: "session-a")
        let firstClient = APIClient { request in
            try await firstStub.respond(to: request)
        }
        let firstViewModel = GroupsViewModel(
            apiClient: firstClient,
            tokenStore: firstTokenStore
        )
        await firstViewModel.fetchGroups(forceRefresh: true)
        #expect(firstViewModel.groups.map(\.id) == [1])

        let secondTokenStore = ListViewModelTokenStoreStub(token: "session-b")
        let secondViewModel = GroupsViewModel(
            apiClient: APIClient { _ in
                Issue.record("Unexpected network call while checking cache bootstrap behavior.")
                let response = try #require(
                    HTTPURLResponse(
                        url: URL(string: "http://localhost:8000/api/groups")!,
                        statusCode: 500,
                        httpVersion: nil,
                        headerFields: nil
                    )
                )
                return (Data(), response)
            },
            tokenStore: secondTokenStore
        )

        #expect(secondViewModel.groups.isEmpty)
        #expect(secondViewModel.hasLoaded == false)
    }

    @Test("pairs cache is scoped by injected session token")
    func testPairsCacheScopedByInjectedSessionToken() async throws {
        PairsViewModel.clearCache()

        let firstStub = ListViewModelHTTPStub()
        await firstStub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 10, "current_user_owes_sum": 500]
                ],
                "pagination": [
                    "current_page": 1,
                    "per_page": 40,
                    "last_page": 1,
                    "has_more_pages": false
                ]
            ]
        )
        let firstTokenStore = ListViewModelTokenStoreStub(token: "session-a")
        let firstClient = APIClient { request in
            try await firstStub.respond(to: request)
        }
        let firstViewModel = PairsViewModel(
            apiClient: firstClient,
            tokenStore: firstTokenStore
        )
        await firstViewModel.fetchPairs(forceRefresh: true)
        #expect(firstViewModel.pairs.map(\.id) == [10])

        let secondTokenStore = ListViewModelTokenStoreStub(token: "session-b")
        let secondViewModel = PairsViewModel(
            apiClient: APIClient { _ in
                Issue.record("Unexpected network call while checking cache bootstrap behavior.")
                let response = try #require(
                    HTTPURLResponse(
                        url: URL(string: "http://localhost:8000/api/pairs")!,
                        statusCode: 500,
                        httpVersion: nil,
                        headerFields: nil
                    )
                )
                return (Data(), response)
            },
            tokenStore: secondTokenStore
        )

        #expect(secondViewModel.pairs.isEmpty)
        #expect(secondViewModel.hasLoaded == false)
    }

    private func queryItems(from url: URL) -> [URLQueryItem] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    }

    private func queryValue(_ name: String, in items: [URLQueryItem]) -> String? {
        items.first(where: { $0.name == name })?.value
    }
}

private actor ListViewModelHTTPStub {
    private struct StubbedResponse {
        let statusCode: Int
        let jsonObject: Any
    }

    private var queue: [StubbedResponse] = []
    private var requests: [URLRequest] = []

    func enqueue(statusCode: Int, jsonObject: Any) {
        queue.append(StubbedResponse(statusCode: statusCode, jsonObject: jsonObject))
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let response = queue.isEmpty
            ? StubbedResponse(statusCode: 500, jsonObject: ["message": "missing_stub_response"])
            : queue.removeFirst()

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

private final class ListViewModelTokenStoreStub: SessionTokenStore {
    private var token: String?

    init(token: String? = nil) {
        self.token = token
    }

    var isLoggedIn: Bool {
        token != nil
    }

    func saveToken(_ token: String) {
        self.token = token
    }

    func getToken() -> String? {
        token
    }

    func clearToken() {
        token = nil
    }
}
