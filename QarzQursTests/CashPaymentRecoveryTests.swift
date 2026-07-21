import Foundation
import XCTest
@testable import Qarz_Qurs

final class CashPaymentRecoveryDecodingTests: XCTestCase {
    func testDecodesPaginatedFormatterPayloadWithNumericScopesAndTenderEvidence() throws {
        let payload = try JSONDecoder().decode(
            FlexibleListPayload<CashPaymentRequest>.self,
            from: Data(
                #"{"data":[{"id":42,"scope_type":1,"scope_id":77,"payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","reviewed_fx_rate":"12000.000000000000","status":1}],"pagination":{"current_page":1,"per_page":100,"last_page":2,"total":2,"from":1,"to":1,"has_more_pages":true}}"#.utf8
            )
        )

        let request = try XCTUnwrap(payload.items.first)
        XCTAssertEqual(request.scopeType, .group)
        XCTAssertEqual(request.scopeId, 77)
        XCTAssertEqual(request.status, "1")
        XCTAssertEqual(request.amount, 900)
        XCTAssertEqual(request.tenderAmount, 10_800_000)
        XCTAssertEqual(request.tenderCurrencyCode, "UZS")
        XCTAssertEqual(payload.pagination?.currentPage, 1)
        XCTAssertEqual(payload.pagination?.lastPage, 2)
        XCTAssertTrue(payload.pagination?.hasMorePages == true)
        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 10_800_000, code: "UZS")
        )
    }

    func testRoleAndTerminalStatusActionsFailClosed() throws {
        let pending = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(#"{"id":1,"payer_id":10,"receiver_id":20,"status":1}"#.utf8)
        )
        let terminal = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(#"{"id":2,"payer_id":10,"receiver_id":20,"status":2}"#.utf8)
        )

        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 20),
            [.confirm, .dispute]
        )
        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 10),
            [.cancel]
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 99).isEmpty
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: terminal, currentUserId: 20).isEmpty
        )
    }

    func testRecoveryEndpointCarriesPaginationQuery() throws {
        let url = try XCTUnwrap(APIEndpoints.Path.meCashPaymentRequests(page: 3, perPage: 100).url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        XCTAssertTrue(url.path.hasSuffix("/api/me/cash-payment-requests"))
        XCTAssertEqual(components.queryItems?.first(where: { $0.name == "page" })?.value, "3")
        XCTAssertEqual(components.queryItems?.first(where: { $0.name == "per_page" })?.value, "100")
    }
}

@MainActor
final class ActivityCashPaymentRecoveryTests: XCTestCase {
    func testLoadsEveryPageAndRemovesRequestAfterRoleSafeAction() async throws {
        let stub = CashPaymentRecoveryStub()
        let client = APIClient(
            tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
            dataLoader: stub.load
        )
        let viewModel = ActivityViewModel(apiClient: client)

        await viewModel.refreshPendingCashPaymentRequests()

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41, 42])
        let requestedPages = await stub.requestedPages()
        XCTAssertEqual(requestedPages, [1, 2])
        XCTAssertEqual(viewModel.pendingCashPaymentRequests[1].scopeType, .group)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests[1].tenderAmount, 10_800_000)

        let succeeded = await viewModel.performCashPaymentRequestAction(
            .confirm,
            requestID: 42,
            currentUserId: 20
        )

        XCTAssertTrue(succeeded)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41])
        XCTAssertNil(viewModel.cashPaymentRequestActionID)
        XCTAssertNil(viewModel.cashPaymentErrorMessage)
        let mutations = await stub.mutations()
        XCTAssertEqual(mutations.count, 1)
        XCTAssertEqual(mutations.first?.method, "POST")
        XCTAssertTrue(mutations.first?.path.hasSuffix("/cash-payment-requests/42/confirm") == true)
    }

    func testViewModelRejectsAnActionNotAllowedForTheCurrentRoleWithoutNetworkMutation() async {
        let stub = CashPaymentRecoveryStub()
        let client = APIClient(
            tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
            dataLoader: stub.load
        )
        let viewModel = ActivityViewModel(apiClient: client)
        await viewModel.refreshPendingCashPaymentRequests()

        let succeeded = await viewModel.performCashPaymentRequestAction(
            .cancel,
            requestID: 41,
            currentUserId: 20
        )

        XCTAssertFalse(succeeded)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41, 42])
        XCTAssertNotNil(viewModel.cashPaymentErrorMessage)
        let mutations = await stub.mutations()
        XCTAssertTrue(mutations.isEmpty)
    }
}

private final class CashPaymentRecoveryTokenStore: SessionTokenStore {
    private let lock = NSLock()
    private var token: String?

    var isLoggedIn: Bool { getToken() != nil }

    init(token: String?) {
        self.token = token
    }

    func saveToken(_ token: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        self.token = token
        return true
    }

    func getToken() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return token
    }

    func clearToken() {
        lock.lock()
        defer { lock.unlock() }
        token = nil
    }
}

private actor CashPaymentRecoveryStub {
    struct Mutation: Equatable {
        let method: String
        let path: String
    }

    private var pages: [Int] = []
    private var recordedMutations: [Mutation] = []

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let method = request.httpMethod ?? "GET"
        let data: Data

        if method == "GET", url.path.hasSuffix("/me/cash-payment-requests") {
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let page = Int(components?.queryItems?.first(where: { $0.name == "page" })?.value ?? "1") ?? 1
            pages.append(page)
            switch page {
            case 1:
                data = Data(
                    #"{"data":[{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}],"pagination":{"current_page":1,"per_page":100,"last_page":2,"total":2,"from":1,"to":1,"has_more_pages":true}}"#.utf8
                )
            case 2:
                data = Data(
                    #"{"data":[{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","status":1}],"pagination":{"current_page":2,"per_page":100,"last_page":2,"total":2,"from":2,"to":2,"has_more_pages":false}}"#.utf8
                )
            default:
                throw URLError(.badServerResponse)
            }
        } else if method == "POST", url.path.hasSuffix("/cash-payment-requests/42/confirm") {
            recordedMutations.append(Mutation(method: method, path: url.path))
            data = Data(
                #"{"data":{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","status":2}}"#.utf8
            )
        } else {
            throw URLError(.unsupportedURL)
        }

        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        ) else {
            throw URLError(.badServerResponse)
        }
        return (data, response)
    }

    func requestedPages() -> [Int] {
        pages
    }

    func mutations() -> [Mutation] {
        recordedMutations
    }
}
