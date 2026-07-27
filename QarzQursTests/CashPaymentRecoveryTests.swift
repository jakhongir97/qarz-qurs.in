import Foundation
import XCTest
@testable import Qarz_Qurs

final class CashPaymentRecoveryDecodingTests: XCTestCase {
    /// A cash request is stated in its OWN `amount`/`currency_code` and nothing else.
    /// This used to assert the opposite — that the row rendered a `tender_amount` in a
    /// `tender_currency_code` — but no such columns exist: they were invented in the
    /// vendored `backend/` spec and were never migrated upstream. Reading them meant a
    /// $9.00 request rendered as 10 800 000 so'm. The fixture keeps the dead keys to
    /// prove the decoder now ignores them rather than choking.
    func testDecodesPaginatedFormatterPayloadAndIgnoresUnknownTenderKeys() throws {
        let payload = try JSONDecoder().decode(
            FlexibleListPayload<CashPaymentRequest>.self,
            from: Data(
                #"{"data":[{"id":42,"scope_type":1,"scope_id":77,"payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","reviewed_fx_rate":"12000.000000000000","status":1}],"pagination":{"current_page":1,"per_page":100,"last_page":2,"total":2,"from":1,"to":1,"has_more_pages":true}}"#.utf8
            )
        )

        let request = try XCTUnwrap(payload.items.first)
        XCTAssertEqual(request.scopeType, .group)
        XCTAssertEqual(request.scopeId, 77)
        XCTAssertEqual(request.status, .pending)
        XCTAssertEqual(request.amount, 900)
        XCTAssertEqual(request.currencyCode, "USD")
        XCTAssertEqual(payload.pagination?.currentPage, 1)
        XCTAssertEqual(payload.pagination?.lastPage, 2)
        XCTAssertTrue(payload.pagination?.hasMorePages == true)
        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 900, code: "USD")
        )
    }

    func testCashPaymentRequestDecodesStatusAsIntEnum() throws {
        // §9 `payments.cash_request_status`. The wire value is an integer code and
        // the sibling `status_label` is English prose the client must never read.
        XCTAssertEqual(try decodedRequest(#"{"id":1,"status":1}"#).status, .pending)
        XCTAssertEqual(try decodedRequest(#"{"id":2,"status":2}"#).status, .confirmed)
        XCTAssertEqual(try decodedRequest(#"{"id":3,"status":5}"#).status, .expired)

        // An unknown code must degrade to nil, not fail the whole payload — one
        // new server state must not cost the receiver every row on the screen.
        let unknown = try decodedRequest(#"{"id":4,"status":6}"#)
        XCTAssertEqual(unknown.id, 4)
        XCTAssertNil(unknown.status)
    }

    func testCashPaymentRequestFallsBackToCreatedAtForRequestedAt() throws {
        XCTAssertEqual(
            try decodedRequest(
                #"{"id":1,"requested_at":"2026-07-26T10:00:00Z","created_at":"2026-07-25T09:00:00Z"}"#
            ).requestedAt,
            "2026-07-26T10:00:00Z"
        )
        // The embedded-history shape carries no `requested_at`…
        XCTAssertEqual(
            try decodedRequest(#"{"id":2,"created_at":"2026-07-25T09:00:00Z"}"#).requestedAt,
            "2026-07-25T09:00:00Z"
        )
        // …and the cash-request formatter carries no row timestamp at all, which
        // is why these rows used to render dateless.
        XCTAssertNotNil(
            try decodedRequest(#"{"id":3,"requested_at":"2026-07-26T10:00:00Z"}"#).requestedAt
        )
    }

    func testCashPaymentRequestDecodesShortfallAndConfirmedPaymentId() throws {
        let request = try decodedRequest(
            #"{"id":16,"scope_type":2,"scope_id":12,"payer_id":51,"receiver_id":50,"amount":"50000.00","requested_amount":"50000.00","shortfall_amount":"1500.00","currency_code":"UZS","status":2,"status_label":"Pending receiver confirmation","idempotency_key":null,"confirmed_payment_id":null,"failure_reason":"Partially recorded: the obligation shrank while the request was pending.","requested_at":"2026-07-26T10:00:00Z","confirmed_at":null,"cancelled_at":null,"disputed_at":null,"expires_at":null}"#
        )

        XCTAssertEqual(request.requestedAmount, 5_000_000)
        XCTAssertEqual(request.shortfallAmount, 150_000)
        // Null even on a successful confirm when nothing could be applied, so it
        // is never a success signal — `status` is the only one.
        XCTAssertNil(request.confirmedPaymentId)
        XCTAssertNotNil(request.failureReason)
        XCTAssertNil(request.expiresAt)
    }

    func testShortfallTextSurfacesOnlyWhenNonZero() throws {
        XCTAssertNil(
            PayFlowComponentSupport.cashRequestShortfallText(
                try decodedRequest(#"{"id":1,"currency_code":"UZS","shortfall_amount":"0.00"}"#),
                fallbackCurrencyCode: "UZS"
            )
        )
        XCTAssertNil(
            PayFlowComponentSupport.cashRequestShortfallText(
                try decodedRequest(#"{"id":2,"currency_code":"UZS"}"#),
                fallbackCurrencyCode: "UZS"
            )
        )

        let surfaced = try XCTUnwrap(
            PayFlowComponentSupport.cashRequestShortfallText(
                try decodedRequest(#"{"id":3,"currency_code":"UZS","shortfall_amount":"1500.00"}"#),
                fallbackCurrencyCode: "UZS"
            )
        )
        XCTAssertTrue(
            surfaced.contains(MoneyCodec.currencyString(fromMinorUnits: 150_000, code: "UZS")),
            surfaced
        )
    }

    func testRoleAndTerminalStatusActionsFailClosed() throws {
        let pending = try decodedRequest(#"{"id":1,"payer_id":10,"receiver_id":20,"status":1}"#)
        let terminal = try decodedRequest(#"{"id":2,"payer_id":10,"receiver_id":20,"status":2}"#)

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

    /// The local persistence in `AppState` encodes these rows and decodes them back on
    /// the next launch. The synthesized encoder wrote `amount` as a bare minor-unit
    /// integer, which `decodeMinorUnits` reads as MAJOR units per Contract §1 — so a
    /// 9.00 handover came back as 900.00, and every relaunch multiplied it again.
    func testMoneySurvivesAnEncodeDecodeRoundTrip() throws {
        let original = try decodedRequest(
            #"{"id":42,"scope_type":1,"scope_id":77,"payer_id":10,"receiver_id":20,"amount":"9.00","requested_amount":"12.50","shortfall_amount":"3.50","currency_code":"USD","status":1,"requested_at":"2026-07-27T10:00:00Z"}"#
        )
        XCTAssertEqual(original.amount, 900)

        let restored = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: JSONEncoder().encode(original)
        )

        XCTAssertEqual(restored.amount, original.amount)
        XCTAssertEqual(restored.requestedAmount, original.requestedAmount)
        XCTAssertEqual(restored.shortfallAmount, original.shortfallAmount)
        XCTAssertEqual(restored.currencyCode, original.currencyCode)
        XCTAssertEqual(restored.status, original.status)
        XCTAssertEqual(restored.scopeType, original.scopeType)
        XCTAssertEqual(restored.scopeId, original.scopeId)
        XCTAssertEqual(restored.requestedAt, original.requestedAt)
    }

    /// With no read route the client can never learn a handover was confirmed or
    /// cancelled elsewhere, so a persisted blob that never ages out would claim
    /// "awaiting confirmation" forever.
    func testPruningDropsTerminalAndExpiredRequests() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let fresh = try decodedRequest(
            #"{"id":1,"status":1,"amount":"5.00","currency_code":"UZS","requested_at":"2026-07-27T10:00:00Z"}"#
        )
        let stale = try decodedRequest(
            #"{"id":2,"status":1,"amount":"5.00","currency_code":"UZS","requested_at":"2020-01-01T10:00:00Z"}"#
        )
        let confirmed = try decodedRequest(
            #"{"id":3,"status":2,"amount":"5.00","currency_code":"UZS","requested_at":"2026-07-27T10:00:00Z"}"#
        )

        let kept = AppState.prunedCashPaymentRequests(
            [fresh, stale, confirmed],
            now: try XCTUnwrap(DateParser.parse("2026-07-27T12:00:00Z"))
        )
        XCTAssertEqual(kept.map(\.id), [1])

        // A pending row whose own requested_at is far in the past is dropped whatever
        // "now" happens to be, so the window cannot be defeated by a stale clock.
        XCTAssertTrue(AppState.prunedCashPaymentRequests([stale], now: now).isEmpty)
    }

    private func decodedRequest(_ json: String) throws -> CashPaymentRequest {
        try JSONDecoder().decode(CashPaymentRequest.self, from: Data(json.utf8))
    }
}

@MainActor
final class ActivityCashPaymentRecoveryTests: XCTestCase {
    func testPendingCashInboxMakesNoRequestAndReportsNoError() async {
        let stub = CashPaymentRecoveryStub()
        let client = APIClient(
            tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
            dataLoader: stub.load
        )
        let viewModel = ActivityViewModel(apiClient: client)

        await viewModel.refreshPendingCashPaymentRequests()

        // The old sweep of /me/cash-payment-requests could only ever fill the card
        // with a 404 the reader was invited to retry forever.
        XCTAssertTrue(viewModel.pendingCashPaymentRequests.isEmpty)
        XCTAssertNil(viewModel.cashPaymentErrorMessage)
        let requestedPages = await stub.requestedPages()
        XCTAssertTrue(requestedPages.isEmpty)
        let mutations = await stub.mutations()
        XCTAssertTrue(mutations.isEmpty)

        XCTAssertEqual(ActivityCashRequestInboxAvailability.current, .localOnly)
        XCTAssertNotNil(ActivityCashRequestInboxAvailability.current.limitationNotice)
    }

    func testAdoptedCashRequestsMergeByIdAndDriveRoleSafeActions() async throws {
        let stub = CashPaymentRecoveryStub()
        let client = APIClient(
            tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
            dataLoader: stub.load
        )
        let viewModel = ActivityViewModel(apiClient: client)

        // `POST /pay` echoing back `data.cash_payment_requests` is the only moment
        // the app is ever told a request exists.
        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}"#),
            try Self.request(#"{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":1}"#)
        ])
        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"10.00","currency_code":"USD","status":1}"#)
        ])

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41, 42])
        XCTAssertEqual(viewModel.pendingCashPaymentRequests[1].scopeType, .group)
        // The re-adopted row REPLACES the first: 9.00 -> 10.00. This used to be proved
        // by watching `tender_amount` move, which is a field the backend never sends.
        XCTAssertEqual(viewModel.pendingCashPaymentRequests[1].amount, 1000)

        // User 20 is the RECEIVER of 41, so cancel is not theirs to take.
        let refused = await viewModel.performCashPaymentRequestAction(
            .cancel,
            requestID: 41,
            currentUserId: 20
        )
        XCTAssertFalse(refused)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41, 42])
        XCTAssertNotNil(viewModel.cashPaymentErrorMessage)
        let refusedMutations = await stub.mutations()
        XCTAssertTrue(refusedMutations.isEmpty)

        let confirmed = await viewModel.performCashPaymentRequestAction(
            .confirm,
            requestID: 42,
            currentUserId: 20
        )

        XCTAssertTrue(confirmed)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41])
        XCTAssertNil(viewModel.cashPaymentRequestActionID)
        XCTAssertNil(viewModel.cashPaymentErrorMessage)
        let mutations = await stub.mutations()
        XCTAssertEqual(mutations.count, 1)
        XCTAssertEqual(mutations.first?.method, "POST")
        XCTAssertTrue(mutations.first?.path.hasSuffix("/cash-payment-requests/42/confirm") == true)
    }

    /// The badge (`AppState`) and this card must be two views of ONE set. The seam
    /// is `CashPaymentRequestInboxStore`, and adoption is the only way in.
    func testAdoptingARequestReachesTheInboxStoreExactlyOnce() async throws {
        let store = FakeCashPaymentRequestInboxStore()
        let viewModel = Self.viewModel()
        viewModel.attachInboxStore(store)

        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}"#)
        ])

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41])
        XCTAssertEqual(store.adoptedBatches.count, 1)
        XCTAssertEqual(store.allAdopted.map(\.id), [41])
    }

    /// The store has no delete API on purpose: replacing the row with its terminal
    /// status is what drops it out of the badge count. So a confirm has to write
    /// the SERVER's returned request through, not merely forget the local one.
    func testConfirmingWritesTheTerminalRequestBackToTheStore() async throws {
        let stub = CashPaymentRecoveryStub()
        let store = FakeCashPaymentRequestInboxStore()
        let viewModel = Self.viewModel(stub: stub)
        viewModel.attachInboxStore(store)

        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":1}"#)
        ])
        let confirmed = await viewModel.performCashPaymentRequestAction(
            .confirm,
            requestID: 42,
            currentUserId: 20
        )

        XCTAssertTrue(confirmed)
        XCTAssertTrue(viewModel.pendingCashPaymentRequests.isEmpty)
        XCTAssertEqual(store.adoptedBatches.count, 2)
        let writtenBack = try XCTUnwrap(store.allAdopted.last)
        XCTAssertEqual(writtenBack.id, 42)
        XCTAssertEqual(writtenBack.status, .confirmed)
        XCTAssertNotEqual(writtenBack.status, .pending)
    }

    func testATerminalStatusRequestNeverSitsUnderThePendingHeading() async throws {
        let store = FakeCashPaymentRequestInboxStore()
        let viewModel = Self.viewModel()
        viewModel.attachInboxStore(store)

        // CONFIRMED(2), CANCELLED(3), DISPUTED(4), EXPIRED(5).
        let terminal = try [2, 3, 4, 5].map {
            try Self.request(#"{"id":\#(50 + $0),"payer_id":10,"receiver_id":20,"status":\#($0)}"#)
        }
        await viewModel.adoptCashPaymentRequests(terminal)

        XCTAssertTrue(viewModel.pendingCashPaymentRequests.isEmpty)
        // …but the store still has to see them: carrying the terminal status is
        // exactly how a settled handover leaves the badge count.
        XCTAssertEqual(store.allAdopted.map(\.id), [52, 53, 54, 55])

        // An unclassifiable handover is the one case where dropping the row would
        // take away the receiver's only way to confirm it.
        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":60,"payer_id":10,"receiver_id":20}"#)
        ])
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [60])
    }

    /// The `.cashPaymentRequestsCreated` broadcast and this view's first `.task`
    /// race, and the loser must not be the badge.
    func testAttachInboxStoreFlushesWhatTheCardAlreadyHolds() async throws {
        let store = FakeCashPaymentRequestInboxStore()
        let viewModel = Self.viewModel()

        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":41,"payer_id":10,"receiver_id":20,"status":1}"#)
        ])
        XCTAssertTrue(store.allAdopted.isEmpty)

        viewModel.attachInboxStore(store)

        XCTAssertEqual(store.allAdopted.map(\.id), [41])
    }

    /// Flipping `current` to `.serverListed` the day a listing endpoint ships must
    /// retire the whole caveat in one move, not leave half of it behind.
    func testInboxAvailabilityCopyDiffersEmptyVsPopulated() throws {
        let limitation = try XCTUnwrap(ActivityCashRequestInboxAvailability.localOnly.limitationNotice)
        let empty = try XCTUnwrap(ActivityCashRequestInboxAvailability.localOnly.emptyStateNotice)
        XCTAssertFalse(limitation.isEmpty)
        XCTAssertFalse(empty.isEmpty)
        XCTAssertNotEqual(limitation, empty)

        XCTAssertNil(ActivityCashRequestInboxAvailability.serverListed.limitationNotice)
        XCTAssertNil(ActivityCashRequestInboxAvailability.serverListed.emptyStateNotice)
    }

    private static func viewModel(stub: CashPaymentRecoveryStub = CashPaymentRecoveryStub()) -> ActivityViewModel {
        ActivityViewModel(
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: stub.load
            )
        )
    }

    private static func request(_ json: String) throws -> CashPaymentRequest {
        try JSONDecoder().decode(CashPaymentRequest.self, from: Data(json.utf8))
    }
}

/// Stands in for `AppState`, which is the real conformer. Records every batch so a
/// test can tell "written through once" from "written through twice" — the badge
/// and the card diverge either way.
@MainActor
private final class FakeCashPaymentRequestInboxStore: CashPaymentRequestInboxStore {
    private(set) var adoptedBatches: [[CashPaymentRequest]] = []

    var allAdopted: [CashPaymentRequest] { adoptedBatches.flatMap { $0 } }

    func adoptCashPaymentRequests(_ requests: [CashPaymentRequest]) {
        adoptedBatches.append(requests)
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
            // Recorded, never served: the inbox must not reach for this route at all.
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let page = Int(components?.queryItems?.first(where: { $0.name == "page" })?.value ?? "1") ?? 1
            pages.append(page)
            throw URLError(.unsupportedURL)
        } else if method == "POST", url.path.hasSuffix("/cash-payment-requests/42/confirm") {
            recordedMutations.append(Mutation(method: method, path: url.path))
            data = Data(
                #"{"data":{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","tender_amount":"120000.00","tender_currency_code":"UZS","shortfall_amount":"0.00","status":2}}"#.utf8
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
