import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Pair Detail ViewModel Network Behavior")
@MainActor
struct PairDetailViewModelNetworkTests {
    @Test("fetchPairDetails uses injected API client and paginates pair collections")
    func testFetchPairDetailsPaginationAndInjectedClient() async throws {
        let pairId = 12
        let stub = PairDetailHTTPStub()
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)",
            statusCode: 200,
            jsonObject: [
                "pair": [
                    "id": pairId,
                    "user_min_id": 1,
                    "user_max_id": 2
                ]
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/due",
            statusCode: 200,
            jsonObject: [
                "data": [
                    "pair_id": pairId,
                    "actor_id": 1,
                    "other_user_id": 2,
                    "total_due": 2_500
                ]
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/expenses",
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 101, "title": "Trip", "planned_amount": 5_000]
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
            method: "GET",
            path: "/api/pairs/\(pairId)/expenses",
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 101, "title": "Trip duplicate", "planned_amount": 6_000],
                    ["id": 102, "title": "Food", "planned_amount": 1_000]
                ],
                "pagination": [
                    "current_page": 2,
                    "per_page": 40,
                    "last_page": 2,
                    "has_more_pages": false
                ]
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/debts",
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 201, "title": "Loan", "target_amount": "10.00", "mode": 2, "status": 1]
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
            method: "GET",
            path: "/api/pairs/\(pairId)/debts",
            statusCode: 200,
            jsonObject: [
                "data": [
                    ["id": 201, "title": "Loan duplicate", "target_amount": "20.00", "mode": 2, "status": 1],
                    ["id": 202, "title": "Rent", "target_amount": "7.00", "mode": 2, "status": 1]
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
        let viewModel = PairDetailViewModel(pairId: pairId, apiClient: apiClient)

        await viewModel.fetchPairDetails()

        #expect(viewModel.pair?.id == pairId)
        #expect(viewModel.dueSummary?.pairId == pairId)
        #expect(viewModel.dueSummary?.totalDue == 2_500)
        #expect(viewModel.expenses.map(\.id) == [101, 102])
        #expect(viewModel.debts.map(\.id) == [201, 202])
        #expect(viewModel.errorMessage == nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 6)

        let expensesRequests = requests.filter { $0.url?.path == "/api/pairs/\(pairId)/expenses" }
        let debtsRequests = requests.filter { $0.url?.path == "/api/pairs/\(pairId)/debts" }
        #expect(expensesRequests.count == 2)
        #expect(debtsRequests.count == 2)

        let expensePages = try pages(from: expensesRequests)
        let debtPages = try pages(from: debtsRequests)
        #expect(expensePages == [1, 2])
        #expect(debtPages == [1, 2])
        #expect(allPerPageValues(from: expensesRequests) == [40, 40])
        #expect(allPerPageValues(from: debtsRequests) == [40, 40])
    }

    @Test("fetchPairDetails keeps successful snapshots and surfaces first readable error")
    func testFetchPairDetailsPartialFailure() async throws {
        let pairId = 33
        let stub = PairDetailHTTPStub()
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)",
            statusCode: 200,
            jsonObject: [
                "pair": [
                    "id": pairId,
                    "user_min_id": 10,
                    "user_max_id": 20
                ]
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/expenses",
            statusCode: 200,
            jsonObject: [
                "data": []
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/debts",
            statusCode: 200,
            jsonObject: [
                "data": []
            ]
        )
        await stub.enqueue(
            method: "GET",
            path: "/api/pairs/\(pairId)/due",
            statusCode: 500,
            jsonObject: [
                "message": "due_failed"
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PairDetailViewModel(pairId: pairId, apiClient: apiClient)

        await viewModel.fetchPairDetails()

        #expect(viewModel.pair?.id == pairId)
        #expect(viewModel.expenses.isEmpty)
        #expect(viewModel.debts.isEmpty)
        #expect(viewModel.dueSummary == nil)
        #expect(viewModel.errorMessage == "due_failed")
    }

    private func pages(from requests: [URLRequest]) throws -> [Int] {
        let values = try requests.map { request -> Int in
            let queryItems = URLComponents(
                url: try #require(request.url),
                resolvingAgainstBaseURL: false
            )?.queryItems ?? []
            let raw = try #require(queryItems.first(where: { $0.name == "page" })?.value)
            return try #require(Int(raw))
        }
        return values.sorted()
    }

    private func allPerPageValues(from requests: [URLRequest]) -> [Int] {
        requests.compactMap { request in
            guard let url = request.url else { return nil }
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            return queryItems.first(where: { $0.name == "per_page" }).flatMap { Int($0.value ?? "") }
        }.sorted()
    }
}

private actor PairDetailHTTPStub {
    private struct Route: Hashable {
        let method: String
        let path: String
    }

    private struct StubbedResponse {
        let statusCode: Int
        let jsonObject: Any
    }

    private var routeToResponses: [Route: [StubbedResponse]] = [:]
    private var requests: [URLRequest] = []

    func enqueue(method: String, path: String, statusCode: Int, jsonObject: Any) {
        let route = Route(method: method.uppercased(), path: path)
        var queue = routeToResponses[route] ?? []
        queue.append(StubbedResponse(statusCode: statusCode, jsonObject: jsonObject))
        routeToResponses[route] = queue
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let route = Route(
            method: (request.httpMethod ?? "GET").uppercased(),
            path: request.url?.path ?? ""
        )
        var queue = routeToResponses[route] ?? []
        let response = queue.isEmpty
            ? StubbedResponse(statusCode: 500, jsonObject: ["message": "missing_stub_response"])
            : queue.removeFirst()
        routeToResponses[route] = queue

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
