import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("BundlesViewModel Network Behavior")
@MainActor
struct BundlesViewModelNetworkTests {
    @Test("fetchBundles uses injected API client and list endpoint")
    func testFetchBundlesUsesInjectedClient() async throws {
        let groupId = 42
        let stub = BundlesHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    bundleJSON(id: 1, groupId: groupId, title: "Trip", status: 1),
                    bundleJSON(id: 2, groupId: groupId, title: "Rent", status: 2)
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = BundlesViewModel(groupId: groupId, apiClient: apiClient)

        await viewModel.fetchBundles()

        #expect(viewModel.bundles.map(\.id) == [1, 2])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/groups/\(groupId)/expense-bundles")
    }

    @Test("createBundle posts request body and prepends created bundle")
    func testCreateBundlePostsBodyAndPrepends() async throws {
        let groupId = 99
        let stub = BundlesHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": bundleJSON(id: 7, groupId: groupId, title: "Summer", status: 1)
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = BundlesViewModel(groupId: groupId, apiClient: apiClient)

        let createdBundle = await viewModel.createBundle(title: "Summer", note: "Beach")

        #expect(createdBundle?.id == 7)
        #expect(createdBundle?.title == "Summer")
        #expect(viewModel.bundles.first?.id == 7)
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/groups/\(groupId)/expense-bundles")
        let body = try requestJSON(from: request)
        #expect(body["title"] as? String == "Summer")
        #expect(body["note"] as? String == "Beach")
    }

    @Test("finalizeBundle refreshes detail and obligations using injected client")
    func testFinalizeBundleRefreshesSnapshotAndObligations() async throws {
        let groupId = 5
        let bundleId = 12
        let stub = BundlesHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": bundleJSON(id: bundleId, groupId: groupId, title: "Utilities", status: 2)
            ]
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 301,
                        "amount": 4_000,
                        "status": 1,
                        "currency_code": "USD"
                    ]
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = BundlesViewModel(groupId: groupId, apiClient: apiClient)

        let success = await viewModel.finalizeBundle(bundleId: bundleId)

        #expect(success)
        #expect(viewModel.selectedBundle?.id == bundleId)
        #expect(viewModel.bundleObligations.map(\.id) == [301])
        #expect(viewModel.errorMessage == nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 3)
        #expect(requests[0].httpMethod == "POST")
        #expect(requests[0].url?.path == "/api/groups/\(groupId)/expense-bundles/\(bundleId)/finalize")
        #expect(requests[1].httpMethod == "GET")
        #expect(requests[1].url?.path == "/api/groups/\(groupId)/expense-bundles/\(bundleId)")
        #expect(requests[2].httpMethod == "GET")
        #expect(requests[2].url?.path == "/api/groups/\(groupId)/expense-bundles/\(bundleId)/obligations")
    }

    private func bundleJSON(id: Int, groupId: Int, title: String, status: Int) -> [String: Any] {
        [
            "id": id,
            "group_id": groupId,
            "creator_id": 1,
            "title": title,
            "note": "",
            "status": status,
            "created_at": "2026-01-01T00:00:00Z"
        ]
    }

    private func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}

private actor BundlesHTTPStub {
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
