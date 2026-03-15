import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("PayViewModel Network Behavior")
@MainActor
struct PayViewModelNetworkTests {
    @Test("previewPay posts unified preview endpoint and decodes result")
    func testPreviewPayPostsUnifiedPreviewEndpoint() async throws {
        let stub = HTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    "allocations": [
                        [
                            "obligation_id": 1,
                            "source_type": "expense",
                            "source_id": 9,
                            "creditor_id": 2,
                            "remaining_before": 12000,
                            "allocate_amount": 7000,
                            "remaining_after": 5000
                        ]
                    ],
                    "total_allocated": 7000,
                    "amount_left": 5000,
                    "requested_pay_amount": 7000,
                    "total_allocated_pay_amount": 7000,
                    "amount_left_pay_amount": 5000,
                    "pay_currency_code": "USD"
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PayViewModel(scope: .group(55), apiClient: apiClient)

        let success = await viewModel.previewPay(
            amount: nil,
            mode: .all,
            target: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil
        )

        #expect(success)
        #expect(viewModel.preview?.totalAllocated == 7000)
        #expect(viewModel.preview?.amountLeft == 5000)
        #expect(viewModel.preview?.requestedPayAmount == 7000)
        #expect(viewModel.preview?.totalAllocatedPayAmount == 7000)
        #expect(viewModel.preview?.amountLeftPayAmount == 5000)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/pay/preview")

        let body = try requestJSON(from: request)
        #expect(body["scope_type"] as? String == "group")
        #expect(body["scope_id"] as? Int == 55)
        #expect(body["mode"] as? String == "all")
        #expect(body["amount"] == nil)
        #expect(body["strategy"] as? String == "simplified")
    }

    @Test("executePay reuses idempotency key across same-request retry")
    func testExecutePayReusesIdempotencyKeyAcrossRetry() async throws {
        let stub = HTTPStub()
        await stub.enqueue(statusCode: 422, jsonObject: ["message": "validation_failed"])
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    "status": "success",
                    "total_allocated": 2000,
                    "amount_left": 0
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PayViewModel(scope: .pair(88), apiClient: apiClient)

        let target = PayTarget(sourceType: .expense, sourceId: 701)

        let first = await viewModel.executePay(
            amount: 2000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        let second = await viewModel.executePay(
            amount: 2000,
            mode: .target,
            target: target,
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS"
        )

        #expect(!first)
        #expect(second)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        let firstBody = try requestJSON(from: try #require(requests.first))
        let secondBody = try requestJSON(from: try #require(requests.last))

        #expect((requests.first?.url?.path) == "/api/pay")
        #expect((requests.last?.url?.path) == "/api/pay")
        #expect(firstBody["idempotency_key"] as? String == secondBody["idempotency_key"] as? String)
    }

    @Test("refreshExternalIntentStatus uses canonical payment intent endpoint")
    func testRefreshExternalIntentStatusEndpoint() async throws {
        let stub = HTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    "id": "pi_123",
                    "method": "apple_pay",
                    "status": "succeeded",
                    "publishable_key": "pk_test_123"
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PayViewModel(scope: .group(1), apiClient: apiClient)
        viewModel.externalIntent = try decodeExternalIntent(
            from: [
                "id": "pi_123",
                "method": "apple_pay",
                "status": "pending"
            ]
        )

        let refreshed = await viewModel.refreshExternalIntentStatus()

        #expect(refreshed)
        #expect(viewModel.externalIntent?.status == "succeeded")
        #expect(viewModel.externalIntent?.publishableKey == "pk_test_123")

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/payments/intents/pi_123")
    }

    @Test("createExternalIntent posts backend currency_code and decodes returned intent")
    func testCreateExternalIntentUsesBackendCurrencyCode() async throws {
        let stub = HTTPStub()
        await stub.enqueue(
            statusCode: 201,
            jsonObject: [
                "data": [
                    "id": "pi_456",
                    "method": "local_redirect",
                    "status": "requires_action",
                    "currency_code": "USD",
                    "source_currency_code": "UZS",
                    "client_secret": "pi_456_secret_789",
                    "next_action": [
                        "type": "redirect",
                        "url": "https://pay.example.test/checkout/pi_456"
                    ]
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PayViewModel(scope: .pair(88), apiClient: apiClient)

        let created = await viewModel.createExternalIntent(
            amount: 9_900,
            mode: .target,
            target: PayTarget(sourceType: .debt, sourceId: 701),
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS",
            method: .localRedirect
        )

        #expect(created)
        #expect(viewModel.externalIntent?.id == "pi_456")
        #expect(viewModel.externalIntent?.payCurrencyCode == "USD")
        #expect(viewModel.externalIntent?.clientSecret == "pi_456_secret_789")
        #expect(viewModel.externalIntent?.nextAction?.resolvedURLString == "https://pay.example.test/checkout/pi_456")

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/payments/intents")

        let body = try requestJSON(from: request)
        #expect(body["method"] as? String == "local_redirect")
        #expect(body["currency_code"] as? String == "USD")
        #expect(body["pay_currency_code"] as? String == "USD")
        #expect(body["source_currency_code"] as? String == "UZS")
    }

    @Test("createExternalIntentResult posts Apple Pay intent to canonical payments endpoint")
    func testCreateApplePayIntentUsesCanonicalEndpoint() async throws {
        let stub = HTTPStub()
        await stub.enqueue(
            statusCode: 201,
            jsonObject: [
                "data": [
                    "id": "pi_apple_789",
                    "method": "apple_pay",
                    "status": "requires_confirmation",
                    "currency_code": "USD",
                    "client_secret": "pi_apple_789_secret_123",
                    "publishable_key": "pk_live_123",
                    "merchant_label": "Qarz Qurs",
                    "country_code": "UZ"
                ]
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = PayViewModel(scope: .group(3), apiClient: apiClient)

        let intent = try await viewModel.createExternalIntentResult(
            amount: 15_000,
            mode: .target,
            target: PayTarget(sourceType: .debt, sourceId: 28),
            payCurrencyCode: "USD",
            sourceCurrencyCode: "UZS",
            method: .applePay
        )

        #expect(intent.id == "pi_apple_789")
        #expect(intent.clientSecret == "pi_apple_789_secret_123")
        #expect(intent.publishableKey == "pk_live_123")
        #expect(intent.merchantLabel == "Qarz Qurs")
        #expect(intent.countryCode == "UZ")
        #expect(viewModel.externalIntent?.id == "pi_apple_789")

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/payments/intents")

        let body = try requestJSON(from: request)
        #expect(body["method"] as? String == "apple_pay")
        #expect(body["currency_code"] as? String == "USD")
        #expect(body["pay_currency_code"] as? String == "USD")
        #expect(body["source_currency_code"] as? String == "UZS")
    }

    private func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func decodeExternalIntent(from jsonObject: [String: Any]) throws -> ExternalPaymentIntent {
        let data = try JSONSerialization.data(withJSONObject: jsonObject)
        return try JSONDecoder().decode(ExternalPaymentIntent.self, from: data)
    }
}

private actor HTTPStub {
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
