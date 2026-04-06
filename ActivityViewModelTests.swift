import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Activity ViewModel Behavior")
@MainActor
struct ActivityViewModelTests {
    @Test("fetchObligations paginates pay and receive balances and rebuilds dated sections")
    func testFetchObligationsPaginationAndSections() async throws {
        let stub = ActivityHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .pay,
                items: [
                    balanceItemPayload(
                        obligationId: 101,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 1_001,
                        amount: 500,
                        createdAt: "2026-03-01T10:00:00Z"
                    )
                ],
                currentPage: 1,
                lastPage: 2,
                hasMorePages: true
            )
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .receive,
                items: [
                    balanceItemPayload(
                        obligationId: 201,
                        type: .receive,
                        sourceType: .expense,
                        sourceId: 2_001,
                        amount: 1_000,
                        createdAt: "2026-03-02T09:00:00Z"
                    )
                ],
                currentPage: 1,
                lastPage: 2,
                hasMorePages: true
            )
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .pay,
                items: [
                    balanceItemPayload(
                        obligationId: 102,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 1_002,
                        amount: 700,
                        createdAt: "2026-03-03T11:00:00Z"
                    )
                ],
                currentPage: 2,
                lastPage: 2,
                hasMorePages: false
            )
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .receive,
                items: [
                    balanceItemPayload(
                        obligationId: 202,
                        type: .receive,
                        sourceType: .expense,
                        sourceId: 2_002,
                        amount: 300,
                        createdAt: "2026-03-02T18:00:00Z"
                    )
                ],
                currentPage: 2,
                lastPage: 2,
                hasMorePages: false
            )
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)
        let viewModel = ActivityViewModel(
            apiClient: apiClient,
            balancesRepository: repository
        )

        await viewModel.fetchObligations(forceRefresh: true)
        let lastVisibleItemID = try #require(viewModel.obligations.last?.id)
        await viewModel.loadMoreIfNeeded(
            currentItemID: lastVisibleItemID,
            lastVisibleItemID: lastVisibleItemID
        )

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.obligations.map(\.createdAt) == [
            "2026-03-03T11:00:00Z",
            "2026-03-02T18:00:00Z",
            "2026-03-02T09:00:00Z",
            "2026-03-01T10:00:00Z"
        ])
        #expect(viewModel.sections.count == 3)
        #expect(viewModel.sections.map { $0.items.map(\.createdAt) } == [
            ["2026-03-03T11:00:00Z"],
            ["2026-03-02T18:00:00Z", "2026-03-02T09:00:00Z"],
            ["2026-03-01T10:00:00Z"]
        ])
        #expect(viewModel.item(for: viewModel.obligations[1].id)?.obligationId == 202)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 4)
        #expect(queryValue("type", in: queryItems(from: try #require(requests[0].url))) == "pay")
        #expect(queryValue("page", in: queryItems(from: try #require(requests[0].url))) == "1")
        #expect(queryValue("type", in: queryItems(from: try #require(requests[1].url))) == "receive")
        #expect(queryValue("page", in: queryItems(from: try #require(requests[1].url))) == "1")
        #expect(queryValue("type", in: queryItems(from: try #require(requests[2].url))) == "pay")
        #expect(queryValue("page", in: queryItems(from: try #require(requests[2].url))) == "2")
        #expect(queryValue("type", in: queryItems(from: try #require(requests[3].url))) == "receive")
        #expect(queryValue("page", in: queryItems(from: try #require(requests[3].url))) == "2")
    }

    @Test("fetchObligations falls back to repository for first-page failures when not force refreshed")
    func testFetchObligationsRepositoryFallback() async throws {
        let primaryStub = ActivityHTTPStub()
        await primaryStub.enqueue(statusCode: 500, jsonObject: ["message": "primary_down"])
        await primaryStub.enqueue(statusCode: 500, jsonObject: ["message": "primary_down"])

        let fallbackStub = ActivityHTTPStub()
        await fallbackStub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .pay,
                items: [
                    balanceItemPayload(
                        obligationId: 301,
                        type: .pay,
                        sourceType: .debt,
                        sourceId: 3_001,
                        amount: 800,
                        createdAt: "2026-03-04T10:00:00Z"
                    )
                ],
                currentPage: 1,
                lastPage: 1,
                hasMorePages: false
            )
        )
        await fallbackStub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(
                type: .receive,
                items: [
                    balanceItemPayload(
                        obligationId: 401,
                        type: .receive,
                        sourceType: .expense,
                        sourceId: 4_001,
                        amount: 1_200,
                        createdAt: "2026-03-05T12:00:00Z"
                    )
                ],
                currentPage: 1,
                lastPage: 1,
                hasMorePages: false
            )
        )

        let primaryClient = APIClient { request in
            try await primaryStub.respond(to: request)
        }
        let fallbackClient = APIClient { request in
            try await fallbackStub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: fallbackClient, cacheTTL: 60)
        let viewModel = ActivityViewModel(
            apiClient: primaryClient,
            balancesRepository: repository
        )

        await viewModel.fetchObligations(forceRefresh: false)

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.obligations.count == 2)
        #expect(viewModel.obligations.map(\.createdAt) == [
            "2026-03-05T12:00:00Z",
            "2026-03-04T10:00:00Z"
        ])
        #expect((await primaryStub.capturedRequests()).count == 2)
        #expect((await fallbackStub.capturedRequests()).count == 2)
    }

    @Test("exportActivity writes csv data to a temporary file and preserves export query parameters")
    func testExportActivityWritesFileAndEncodesQuery() async throws {
        let stub = ActivityHTTPStub()
        let csvData = Data("date,amount\n2026-01-01,10\n".utf8)
        await stub.enqueue(
            statusCode: 200,
            data: csvData,
            contentType: "text/csv"
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)
        let viewModel = ActivityViewModel(
            apiClient: apiClient,
            balancesRepository: repository
        )

        let exportedURL = try #require(
            await viewModel.exportActivity(
                format: .csv,
                contextType: .group,
                contextId: 42,
                dateFrom: "2026-01-01",
                dateTo: "2026-01-31"
            )
        )
        defer { try? FileManager.default.removeItem(at: exportedURL) }

        #expect(viewModel.exportErrorMessage == nil)
        #expect(exportedURL.pathExtension == "csv")
        #expect(exportedURL.lastPathComponent.hasPrefix("activity-export-"))
        #expect(FileManager.default.fileExists(atPath: exportedURL.path))
        #expect(try Data(contentsOf: exportedURL) == csvData)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/activity/export.csv")
        let queryItems = queryItems(from: try #require(request.url))
        #expect(queryValue("context_type", in: queryItems) == "group")
        #expect(queryValue("context_id", in: queryItems) == "42")
        #expect(queryValue("date_from", in: queryItems) == "2026-01-01")
        #expect(queryValue("date_to", in: queryItems) == "2026-01-31")
    }

    private func balancesPayload(
        type: BalanceType,
        items: [[String: Any]],
        currentPage: Int,
        lastPage: Int,
        hasMorePages: Bool
    ) -> [String: Any] {
        [
            "data": [
                "type": type.rawValue,
                "totals": [
                    "pay": type == .pay ? 1_000 : 0,
                    "receive": type == .receive ? 1_000 : 0
                ],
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

private actor ActivityHTTPStub {
    private enum ResponseBody {
        case jsonObject(Any)
        case data(Data, contentType: String)
    }

    private struct StubbedResponse {
        let statusCode: Int
        let body: ResponseBody
    }

    private var queue: [StubbedResponse] = []
    private var requests: [URLRequest] = []

    func enqueue(statusCode: Int, jsonObject: Any) {
        queue.append(
            StubbedResponse(
                statusCode: statusCode,
                body: .jsonObject(jsonObject)
            )
        )
    }

    func enqueue(statusCode: Int, data: Data, contentType: String) {
        queue.append(
            StubbedResponse(
                statusCode: statusCode,
                body: .data(data, contentType: contentType)
            )
        )
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let response = queue.isEmpty
            ? StubbedResponse(
                statusCode: 500,
                body: .jsonObject(["message": "missing_stub_response"])
            )
            : queue.removeFirst()

        let bodyData: Data
        let contentType: String
        switch response.body {
        case .jsonObject(let jsonObject):
            bodyData = try JSONSerialization.data(withJSONObject: jsonObject)
            contentType = "application/json"
        case .data(let data, let providedContentType):
            bodyData = data
            contentType = providedContentType
        }

        let url = request.url ?? URL(string: "http://localhost:8000/api/fallback")!
        let urlResponse = try #require(
            HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: ["Content-Type": contentType]
            )
        )

        return (bodyData, urlResponse)
    }

    func capturedRequests() -> [URLRequest] {
        requests
    }
}
