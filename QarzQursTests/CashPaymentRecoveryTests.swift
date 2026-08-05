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

    /// A terminal row must never keep claiming "awaiting confirmation", and a row
    /// the server has actually dated as expired must go — but age alone is not
    /// expiry.
    ///
    /// `expires_at` is never written by the backend and nothing sweeps it
    /// (`ListUserCashPaymentRequestsAction.php:14-19` says so in prose), so a
    /// PENDING row stays actionable indefinitely while its obligation stays
    /// reserved. The 24-hour client-side window that used to live here therefore
    /// deleted live rows: a receiver who did not open the app for a day lost the
    /// only confirm path, and the payer lost the Cancel button, while the money
    /// stayed reserved server-side.
    func testPruningDropsTerminalRowsButKeepsUndatedPendingOnes() throws {
        let fresh = try decodedRequest(
            #"{"id":1,"status":1,"amount":"5.00","currency_code":"UZS","requested_at":"2026-07-27T10:00:00Z"}"#
        )
        let old = try decodedRequest(
            #"{"id":2,"status":1,"amount":"5.00","currency_code":"UZS","requested_at":"2020-01-01T10:00:00Z"}"#
        )
        let confirmed = try decodedRequest(
            #"{"id":3,"status":2,"amount":"5.00","currency_code":"UZS","requested_at":"2026-07-27T10:00:00Z"}"#
        )
        let expired = try decodedRequest(
            #"{"id":4,"status":1,"amount":"5.00","currency_code":"UZS","requested_at":"2026-07-27T10:00:00Z","expires_at":"2026-07-27T11:00:00Z"}"#
        )

        let now = try XCTUnwrap(DateParser.parse("2026-07-27T12:00:00Z"))
        let kept = AppState.prunedCashPaymentRequests([fresh, old, confirmed, expired], now: now)

        // The years-old pending row survives: nothing about its age says the
        // server stopped accepting a confirmation for it.
        XCTAssertEqual(kept.map(\.id).sorted(), [1, 2])
    }

    private func decodedRequest(_ json: String) throws -> CashPaymentRequest {
        try JSONDecoder().decode(CashPaymentRequest.self, from: Data(json.utf8))
    }
}

/// The execute idempotency key is the only thing stopping a retried cash
/// settlement from opening a SECOND pending handover: `POST /pay` recognises a
/// retry by `idempotency_key` alone (wepay
/// app/Domain/Payments/Actions/Core/ExecutePayCoreAction.php:79-101). Both DEBUG
/// hooks on `PayViewModel` were built to assert exactly that and neither was ever
/// called, so the guarantee behind a money retry was checked nowhere.
@MainActor
final class PayExecuteIdempotencyTests: XCTestCase {
    func testOneRequestKeepsOneKeyAndAnyChangeMintsANewOne() {
        let viewModel = Self.viewModel()
        let target = PayTarget(sourceType: .expense, sourceId: 41)

        // The store is persistent and process-wide now, and the test plan runs in
        // randomized order — so start from a known-empty one rather than whatever
        // a sibling test left behind.
        viewModel.debugClearExecuteIdempotencyKey()

        let first = Self.key(viewModel, amount: 900, target: target)
        // The column is a uuid server-side and a non-uuid is a 422, not a retry.
        XCTAssertNotNil(UUID(uuidString: first))

        // A retry of the SAME request must reuse the key, or the server cannot
        // tell the retry from a second payment and books both.
        XCTAssertEqual(Self.key(viewModel, amount: 900, target: target), first)

        // Anything the payer changed makes this a different payment, which must
        // not inherit a key that would replay the earlier figure instead.
        let changedAmount = Self.key(viewModel, amount: 1_000, target: target)
        XCTAssertNotEqual(changedAmount, first)
        let changedTarget = Self.key(
            viewModel,
            amount: 1_000,
            target: PayTarget(sourceType: .debt, sourceId: 41)
        )
        XCTAssertNotEqual(changedTarget, changedAmount)

        // Going back to the earlier figure resumes THAT payment rather than
        // starting a third one. The store is keyed by fingerprint, not a single
        // slot, so an interrupted 900 that the payer revisited after trying 1 000
        // still replays its original key — which is what stops the server booking
        // the 900 twice if the first attempt actually landed.
        XCTAssertEqual(Self.key(viewModel, amount: 900, target: target), first)
    }

    func testClearingLetsAnIdenticalSecondPaymentThrough() {
        let viewModel = Self.viewModel()
        let target = PayTarget(sourceType: .expense, sourceId: 41)

        viewModel.debugClearExecuteIdempotencyKey()
        let first = Self.key(viewModel, amount: 900, target: target)
        viewModel.debugClearExecuteIdempotencyKey()

        XCTAssertNotEqual(Self.key(viewModel, amount: 900, target: target), first)
    }

    private static func viewModel() -> PayViewModel {
        PayViewModel(
            scope: .pair(12),
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: { _ in throw URLError(.unsupportedURL) }
            )
        )
    }

    private static func key(
        _ viewModel: PayViewModel,
        amount: Int?,
        target: PayTarget?
    ) -> String {
        viewModel.debugResolveExecuteIdempotencyKey(
            amount: amount,
            mode: .target,
            target: target,
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "USD",
            paymentChannel: .cashOffline
        )
    }
}

@MainActor
final class ActivityCashPaymentRecoveryTests: XCTestCase {
    func testRefreshRecoversEveryServerPageIncludingGroupRequests() async {
        let stub = CashPaymentRecoveryStub()
        let store = FakeCashPaymentRequestInboxStore()
        let client = APIClient(
            tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
            dataLoader: stub.load
        )
        let viewModel = ActivityViewModel(apiClient: client)
        viewModel.attachInboxStore(store)

        await viewModel.refreshPendingCashPaymentRequests()

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [42, 41, 43])
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.first?.scopeType, .group)
        XCTAssertEqual(store.replacedSnapshot.map(\.id), [42, 41, 43])
        XCTAssertTrue(store.allAdopted.isEmpty)
        XCTAssertNil(viewModel.cashPaymentErrorMessage)
        let requestedPages = await stub.requestedPages()
        XCTAssertEqual(requestedPages, [1, 2])
        let mutations = await stub.mutations()
        XCTAssertTrue(mutations.isEmpty)

        // `GET /me/cash-payment-requests` shipped in wepay `dev@6b42a6e`
        // (`routes/api.php:152-153`), and it is the only account-wide source of
        // the rows where this user is the *receiver* — the ones with a
        // confirmation waiting on them. While this was pinned to `.localOnly`
        // the inbox showed only what the payer's own device had just created.
        XCTAssertEqual(ActivityCashRequestInboxAvailability.current, .serverListed)
        // A server-listed inbox speaks for the whole account, so it carries no
        // "this is only part of the picture" caveat.
        XCTAssertNil(ActivityCashRequestInboxAvailability.current.limitationNotice)
    }

    /// This used to assert the opposite — that a 404 stayed silent and latched the
    /// route off for the launch — on the belief that the route did not exist.
    /// `routes/api.php:152-153` registers it and gates it on `identity.verified`,
    /// which refuses with 403, and `ListCashPaymentRequestsController` does no
    /// route-model binding, so it has no 404 of its own to throw. A 404 here can
    /// only be a deploy or proxy fault — exactly the kind that clears itself — so
    /// it has to be reported and the next trigger has to ask again. Latching left
    /// the receiver's only account-wide view of cash waiting on them silently
    /// dead for the rest of the launch.
    func testARouteLevel404IsReportedAndDoesNotStopTheNextRefresh() async throws {
        let stub = CashPaymentRecoveryStub(getStatusCode: 404)
        let viewModel = Self.viewModel(stub: stub)

        await viewModel.refreshPendingCashPaymentRequests()

        XCTAssertNotNil(viewModel.cashPaymentErrorMessage)

        await viewModel.refreshPendingCashPaymentRequests()

        // Two triggers, two round trips: the failure is not remembered.
        let requestedPages = await stub.requestedPages()
        XCTAssertEqual(requestedPages, [1, 1])
        XCTAssertNotNil(viewModel.cashPaymentErrorMessage)
    }

    func testOlderRefreshCannotReplaceANewerLocalAdoption() async throws {
        let stub = CashPaymentRecoveryStub(holdsGETs: true)
        let viewModel = Self.viewModel(stub: stub)
        let refresh = Task { await viewModel.refreshPendingCashPaymentRequests() }
        await stub.waitForGETCount(1)

        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":99,"scope_type":1,"scope_id":9,"payer_id":10,"receiver_id":20,"status":1}"#)
        ])
        await stub.completeGET(
            1,
            json: Self.cashRequestPage(
                #"{"id":42,"scope_type":1,"scope_id":7,"payer_id":10,"receiver_id":20,"status":1}"#
            )
        )
        await refresh.value

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [99])
    }

    func testOnlyNewestConcurrentRefreshMayReplaceTheInbox() async {
        let stub = CashPaymentRecoveryStub(holdsGETs: true)
        let viewModel = Self.viewModel(stub: stub)
        let olderRefresh = Task { await viewModel.refreshPendingCashPaymentRequests() }
        await stub.waitForGETCount(1)
        await stub.completeGET(
            1,
            json: Self.cashRequestPage(
                #"{"id":41,"payer_id":10,"receiver_id":20,"status":1}"#,
                currentPage: 1,
                lastPage: 2,
                hasMorePages: true
            )
        )
        await stub.waitForGETCount(2)

        let newerRefresh = Task { await viewModel.refreshPendingCashPaymentRequests() }
        await stub.waitForGETCount(3)
        await stub.completeGET(
            3,
            json: Self.cashRequestPage(
                #"{"id":99,"payer_id":10,"receiver_id":20,"status":1}"#
            )
        )
        await newerRefresh.value
        await stub.completeGET(
            2,
            json: Self.cashRequestPage(
                #"{"id":42,"payer_id":10,"receiver_id":20,"status":1}"#,
                currentPage: 2,
                lastPage: 2
            )
        )
        await olderRefresh.value

        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [99])
    }

    func testOlderRefreshCannotRestoreARequestAfterActionCompletes() async throws {
        let stub = CashPaymentRecoveryStub(holdsGETs: true)
        let viewModel = Self.viewModel(stub: stub)
        await viewModel.adoptCashPaymentRequests([
            try Self.request(#"{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"status":1}"#)
        ])

        let refresh = Task { await viewModel.refreshPendingCashPaymentRequests() }
        await stub.waitForGETCount(1)
        let confirmed = await viewModel.performCashPaymentRequestAction(
            .confirm,
            requestID: 42,
            currentUserId: 20
        )
        await stub.completeGET(
            1,
            json: Self.cashRequestPage(
                #"{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"status":1}"#
            )
        )
        await refresh.value

        XCTAssertNotNil(confirmed)
        XCTAssertTrue(viewModel.pendingCashPaymentRequests.isEmpty)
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
        XCTAssertNil(refused)
        XCTAssertEqual(viewModel.pendingCashPaymentRequests.map(\.id), [41, 42])
        XCTAssertNotNil(viewModel.cashPaymentErrorMessage)
        let refusedMutations = await stub.mutations()
        XCTAssertTrue(refusedMutations.isEmpty)

        let confirmed = await viewModel.performCashPaymentRequestAction(
            .confirm,
            requestID: 42,
            currentUserId: 20
        )

        XCTAssertNotNil(confirmed)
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

        XCTAssertNotNil(confirmed)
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

    /// The local-only fallback remains honest, while the active server-backed
    /// mode retires both caveats together.
    func testInboxAvailabilityCopyDiffersEmptyVsPopulated() throws {
        let limitation = try XCTUnwrap(ActivityCashRequestInboxAvailability.localOnly.limitationNotice)
        let empty = try XCTUnwrap(ActivityCashRequestInboxAvailability.localOnly.emptyStateNotice)
        XCTAssertFalse(limitation.isEmpty)
        XCTAssertFalse(empty.isEmpty)
        XCTAssertNotEqual(limitation, empty)

        XCTAssertNil(ActivityCashRequestInboxAvailability.serverListed.limitationNotice)
        XCTAssertNil(ActivityCashRequestInboxAvailability.serverListed.emptyStateNotice)
    }

    /// The name on a cash-confirm row is trust-critical — the receiver is being asked
    /// to vouch that a named person handed over money — and until the repository
    /// became injectable this resolution was unreachable: every case here left
    /// `currentUserId` nil and returned before the lookup started.
    func testCashConfirmRowNamesTheCounterpartyFromThePairSnapshot() async throws {
        let tokenStore = CashPaymentRecoveryTokenStore(token: "token")
        let pairStub = PairSnapshotStub()
        let viewModel = ActivityViewModel(
            apiClient: APIClient(
                tokenStore: tokenStore,
                dataLoader: CashPaymentRecoveryStub().load
            ),
            pairSnapshotRepository: PairSnapshotRepository(
                apiClient: APIClient(tokenStore: tokenStore, dataLoader: pairStub.load),
                tokenStore: tokenStore
            )
        )

        await viewModel.adoptCashPaymentRequests(
            [try Self.request(#"{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}"#)],
            currentUserId: 20
        )

        // The reader is the receiver (20), so the row must name the payer (10).
        // Naming the reader back is the exact failure this resolution exists to avoid.
        XCTAssertEqual(viewModel.cashRequestCounterpartyNames[41], "Aziz Karimov")
        let requestedPairIDs = await pairStub.requestedPairIDs()
        XCTAssertEqual(requestedPairIDs, [7])

        // A reader who is neither side has no counterparty to name, and must not be
        // handed the other pair member's name by accident.
        await viewModel.adoptCashPaymentRequests(
            [try Self.request(#"{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}"#)],
            currentUserId: 99
        )
        XCTAssertNil(viewModel.cashRequestCounterpartyNames[41])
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

    private static func cashRequestPage(
        _ request: String,
        currentPage: Int = 1,
        lastPage: Int = 1,
        hasMorePages: Bool = false
    ) -> String {
        #"{"data":[\#(request)],"pagination":{"current_page":\#(currentPage),"per_page":100,"last_page":\#(lastPage),"total":\#(lastPage),"has_more_pages":\#(hasMorePages)}}"#
    }
}

/// Stands in for `AppState`, which is the real conformer. Records every batch so a
/// test can tell "written through once" from "written through twice" — the badge
/// and the card diverge either way.
@MainActor
private final class FakeCashPaymentRequestInboxStore: CashPaymentRequestInboxStore {
    private(set) var adoptedBatches: [[CashPaymentRequest]] = []
    private(set) var replacedSnapshot: [CashPaymentRequest] = []

    var allAdopted: [CashPaymentRequest] { adoptedBatches.flatMap { $0 } }

    func replaceCashPaymentRequests(_ requests: [CashPaymentRequest]) {
        replacedSnapshot = requests
    }

    func adoptCashPaymentRequests(_ requests: [CashPaymentRequest]) {
        adoptedBatches.append(requests)
    }
}

/// Serves `GET /pairs/{id}` so the cash-confirm counterparty resolution has a pair
/// to read a name out of, and records which pair it was asked for.
private actor PairSnapshotStub {
    private var requestedIDs: [Int] = []

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url,
              let id = Int(url.lastPathComponent) else {
            throw URLError(.badURL)
        }
        requestedIDs.append(id)

        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        ) else {
            throw URLError(.badServerResponse)
        }
        return (
            Data(#"{"pair":{"id":\#(id),"users":[{"id":10,"full_name":"Aziz Karimov"},{"id":20,"full_name":"Bek Yusupov"}]}}"#.utf8),
            response
        )
    }

    func requestedPairIDs() -> [Int] {
        requestedIDs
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
    private let holdsGETs: Bool
    /// Non-nil makes every GET answer with this HTTP status instead of a page,
    /// so a route-level 404 can be exercised the way the real backend serves it.
    private let getStatusCode: Int?
    private var getCount = 0
    private var heldGETs: [Int: CheckedContinuation<Data, Error>] = [:]
    private var getCountWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    init(holdsGETs: Bool = false, getStatusCode: Int? = nil) {
        self.holdsGETs = holdsGETs
        self.getStatusCode = getStatusCode
    }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let method = request.httpMethod ?? "GET"
        let data: Data

        if method == "GET", url.path.hasSuffix("/me/cash-payment-requests") {
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let page = Int(components?.queryItems?.first(where: { $0.name == "page" })?.value ?? "1") ?? 1
            let perPage = Int(components?.queryItems?.first(where: { $0.name == "per_page" })?.value ?? "0")
            guard perPage == 100 else { throw URLError(.unsupportedURL) }
            pages.append(page)
            if let getStatusCode {
                guard let response = HTTPURLResponse(
                    url: url,
                    statusCode: getStatusCode,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                ) else {
                    throw URLError(.badServerResponse)
                }
                return (Data(#"{"code":"resource_gone","message":"Not Found"}"#.utf8), response)
            }
            if holdsGETs {
                data = try await withCheckedThrowingContinuation { continuation in
                    getCount += 1
                    heldGETs[getCount] = continuation
                    let ready = getCountWaiters.filter { getCount >= $0.count }
                    getCountWaiters.removeAll { getCount >= $0.count }
                    ready.forEach { $0.continuation.resume() }
                }
            } else {
                switch page {
                case 1:
                    data = Data(
                        #"{"data":[{"id":42,"scope_type":1,"scope_id":77,"payer_id":30,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":1},{"id":41,"scope_type":2,"scope_id":7,"payer_id":10,"receiver_id":20,"amount":"12.50","currency_code":"USD","status":1}],"pagination":{"current_page":1,"per_page":100,"last_page":2,"total":3,"from":1,"to":2,"has_more_pages":true}}"#.utf8
                    )
                case 2:
                    data = Data(
                        #"{"data":[{"id":43,"scope_type":1,"scope_id":78,"payer_id":20,"receiver_id":31,"amount":"5.00","currency_code":"USD","status":1}],"pagination":{"current_page":2,"per_page":100,"last_page":2,"total":3,"from":3,"to":3,"has_more_pages":false}}"#.utf8
                    )
                default:
                    throw URLError(.unsupportedURL)
                }
            }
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

    func waitForGETCount(_ expectedCount: Int) async {
        guard getCount < expectedCount else { return }
        await withCheckedContinuation { continuation in
            getCountWaiters.append((expectedCount, continuation))
        }
    }

    func completeGET(_ ordinal: Int, json: String) {
        guard let continuation = heldGETs.removeValue(forKey: ordinal) else {
            preconditionFailure("No held GET request \(ordinal)")
        }
        continuation.resume(returning: Data(json.utf8))
    }

    func mutations() -> [Mutation] {
        recordedMutations
    }
}

/// `POST /pay` is the only moment the app is ever handed a pending cash request —
/// there is no route to read them back — so this broadcast is the receiver inbox's
/// entire supply line. It was asserted nowhere: the only other `PayViewModel` tests
/// exercise the idempotency key and never look at a response.
@MainActor
final class PayExecuteCashRequestBroadcastTests: XCTestCase {
    func testExecuteBroadcastsTheCashRequestsTheServerOpened() async throws {
        let stub = PayExecuteStub(
            executeJSON: #"{"data":{"success":true,"ledger_status":"pending_receiver_confirmation","total_allocated":"9.00","amount_left":"0.00","source_currency_code":"USD","pay_currency_code":"USD","cash_payment_requests":[{"id":42,"scope_type":2,"scope_id":12,"payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":1}]}}"#
        )
        let recorder = CashPaymentRequestsCreatedRecorder()
        let viewModel = Self.viewModel(stub: stub)

        let previewed = await viewModel.previewPay(input: Self.input)
        let executed = await viewModel.executeReviewedPay(
            matching: Self.input,
            paymentChannel: .cashOffline
        )
        let executeCount = await stub.executeCount()

        XCTAssertTrue(previewed)
        XCTAssertTrue(executed)
        XCTAssertEqual(executeCount, 1)

        // The payload has to arrive under the agreed key AND carry rows: an empty
        // batch reaches the inbox as "nothing pending", which is the same screen as
        // never having posted at all.
        XCTAssertEqual(recorder.received.count, 1)
        let broadcast = try XCTUnwrap(recorder.received.first)
        XCTAssertFalse(broadcast.isEmpty)
        XCTAssertEqual(broadcast.map(\.id), [42])
        XCTAssertEqual(broadcast.first?.amount, 900)
        XCTAssertEqual(broadcast.first?.status, .pending)
        XCTAssertEqual(viewModel.execution?.cashPaymentRequests?.map(\.id), [42])
    }

    func testAnExecuteThatOpenedNoCashRequestBroadcastsNothing() async throws {
        let recorder = CashPaymentRequestsCreatedRecorder()

        // The key absent altogether — an execute that went straight to the ledger.
        let silent = Self.viewModel(
            stub: PayExecuteStub(
                executeJSON: #"{"data":{"success":true,"ledger_status":"recorded","total_allocated":"9.00","amount_left":"0.00"}}"#
            )
        )
        let silentPreviewed = await silent.previewPay(input: Self.input)
        let silentExecuted = await silent.executeReviewedPay(
            matching: Self.input,
            paymentChannel: .cashOffline
        )
        XCTAssertTrue(silentPreviewed)
        XCTAssertTrue(silentExecuted)

        // …and the key present but empty, which must be just as silent.
        let empty = Self.viewModel(
            stub: PayExecuteStub(
                executeJSON: #"{"data":{"success":true,"ledger_status":"recorded","total_allocated":"9.00","amount_left":"0.00","cash_payment_requests":[]}}"#
            )
        )
        let emptyPreviewed = await empty.previewPay(input: Self.input)
        let emptyExecuted = await empty.executeReviewedPay(
            matching: Self.input,
            paymentChannel: .cashOffline
        )
        XCTAssertTrue(emptyPreviewed)
        XCTAssertTrue(emptyExecuted)

        XCTAssertTrue(recorder.received.isEmpty)
        XCTAssertNil(silent.execution?.cashPaymentRequests)
        XCTAssertEqual(empty.execution?.cashPaymentRequests, [])
    }

    private static let input = PayOperationInput(
        scope: .pair(12),
        amount: 900,
        mode: .target,
        target: PayTarget(sourceType: .debt, sourceId: 41),
        payCurrencyCode: "USD",
        sourceCurrencyCode: "USD"
    )

    private static func viewModel(stub: PayExecuteStub) -> PayViewModel {
        PayViewModel(
            scope: .pair(12),
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: stub.load
            )
        )
    }
}

/// Captures `.cashPaymentRequestsCreated` the way `ActivityView` does. Lock-guarded
/// rather than `@MainActor` because the observer block runs synchronously on
/// whichever thread posted, and "posted at all" is one of the assertions.
private final class CashPaymentRequestsCreatedRecorder {
    private let lock = NSLock()
    private var batches: [[CashPaymentRequest]] = []
    private var observer: NSObjectProtocol?

    var received: [[CashPaymentRequest]] {
        lock.lock()
        defer { lock.unlock() }
        return batches
    }

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: .cashPaymentRequestsCreated,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self else { return }
            let requests = notification.userInfo?[CashPaymentRequestsCreatedKey.requests]
                as? [CashPaymentRequest]
            self.lock.lock()
            defer { self.lock.unlock() }
            self.batches.append(requests ?? [])
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

/// Serves the two calls one settle makes: `POST /pay/preview`, whose figures the
/// execute must match before `executableSnapshot` will let it run, and `POST /pay`.
private actor PayExecuteStub {
    private let executeJSON: String
    private var executes = 0

    init(executeJSON: String) {
        self.executeJSON = executeJSON
    }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }

        let json: String
        if url.path.hasSuffix("/pay/preview") {
            json = #"{"data":{"allocations":[{"obligation_id":501,"source_type":1,"source_id":41,"creditor_id":20,"currency_code":"USD","remaining_before":"12.50","allocate_amount":"9.00","remaining_after":"3.50"}],"total_allocated":"9.00","amount_left":"0.00","source_currency_code":"USD","pay_currency_code":"USD"}}"#
        } else if url.path.hasSuffix("/pay") {
            executes += 1
            json = executeJSON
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
        return (Data(json.utf8), response)
    }

    func executeCount() -> Int {
        executes
    }
}
