import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Debts and Expenses ViewModel Network Behavior")
@MainActor
struct DebtsAndExpensesViewModelNetworkTests {
    @Test("createPairDebt posts pair debt payload and refreshes debt list")
    func testCreatePairDebtRequestAndRefresh() async throws {
        let stub = ViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    "id": 77,
                    "status": 1,
                    "mode": 2
                ]
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": []
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = DebtsViewModel(scope: .pair(12), apiClient: apiClient)

        let success = await viewModel.createPairDebt(
            title: "Loan",
            amount: "120.50",
            mode: .repayExact,
            note: "For rent",
            currencyCode: "usd"
        )

        #expect(success)
        #expect(viewModel.errorMessage == nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)

        let createRequest = try #require(requests.first)
        #expect(createRequest.httpMethod == "POST")
        #expect(createRequest.url?.path == "/api/pairs/12/debts")
        let createBody = try requestJSON(from: createRequest)
        #expect(createBody["title"] as? String == "Loan")
        #expect(createBody["amount"] as? String == "120.50")
        #expect(createBody["mode"] as? Int == DebtMode.repayExact.rawValue)
        #expect(createBody["currency_code"] as? String == "USD")
        #expect(createBody["note"] as? String == "For rent")

        let refreshRequest = try #require(requests.last)
        #expect(refreshRequest.httpMethod == "GET")
        #expect(refreshRequest.url?.path == "/api/pairs/12/debts")
        let refreshQueryItems = URLComponents(
            url: try #require(refreshRequest.url),
            resolvingAgainstBaseURL: false
        )?.queryItems ?? []
        #expect(queryValue("page", in: refreshQueryItems) == "1")
        #expect(queryValue("per_page", in: refreshQueryItems) == "40")
    }

    @Test("createExpense in pair scope posts pair expense payload and refreshes expenses")
    func testCreatePairExpenseRequestAndRefresh() async throws {
        let stub = ViewModelHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": []
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ExpensesViewModel(scope: .pair(21), apiClient: apiClient)

        let success = await viewModel.createExpense(
            title: "Lunch",
            amount: "45.25",
            splitType: .equal,
            participants: [],
            currencyCode: "usd"
        )

        #expect(success)
        #expect(viewModel.errorMessage == nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)

        let createRequest = try #require(requests.first)
        #expect(createRequest.httpMethod == "POST")
        #expect(createRequest.url?.path == "/api/pairs/21/expenses")
        let createBody = try requestJSON(from: createRequest)
        #expect(createBody["title"] as? String == "Lunch")
        #expect(createBody["amount"] as? String == "45.25")
        #expect(createBody["currency_code"] as? String == "USD")
        #expect(createBody["split_type"] as? Int == SplitType.equal.rawValue)
        #expect(createBody["participants"] == nil)

        let refreshRequest = try #require(requests.last)
        #expect(refreshRequest.httpMethod == "GET")
        #expect(refreshRequest.url?.path == "/api/pairs/21/expenses")
        let refreshQueryItems = URLComponents(
            url: try #require(refreshRequest.url),
            resolvingAgainstBaseURL: false
        )?.queryItems ?? []
        #expect(queryValue("page", in: refreshQueryItems) == "1")
        #expect(queryValue("per_page", in: refreshQueryItems) == "40")
    }

    @Test("fetchGroupMembers in group scope requests members endpoint and decodes payload")
    func testFetchGroupMembersRequestAndDecode() async throws {
        let stub = ViewModelHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "user_id": 5,
                        "full_name": "Ali Valiyev",
                        "role": "member",
                        "status": "active"
                    ]
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ExpensesViewModel(scope: .group(33), apiClient: apiClient)

        let members = try await viewModel.fetchGroupMembers()
        #expect(members.count == 1)
        #expect(members.first?.userId == 5)
        #expect(members.first?.resolvedFullName == "Ali Valiyev")

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/groups/33/members")
    }

    @Test("fetchGroupMembers in pair scope returns empty without issuing network request")
    func testFetchGroupMembersPairScopeNoRequest() async throws {
        let stub = ViewModelHTTPStub()
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ExpensesViewModel(scope: .pair(12), apiClient: apiClient)

        let members = try await viewModel.fetchGroupMembers()
        #expect(members.isEmpty)
        #expect(await stub.capturedRequests().isEmpty)
    }

    private func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func queryValue(_ name: String, in items: [URLQueryItem]) -> String? {
        items.first(where: { $0.name == name })?.value
    }
}

private actor ViewModelHTTPStub {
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
