import Foundation
import SwiftUI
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

/// The silent reconcile after the quick-pay sheet closes re-reads the pages
/// already on screen. It rebuilds them into a fresh array, so the keyset cursor
/// has to come off THAT array — reading the accumulated one instead handed every
/// page past the first the same globally-oldest id, and `appendUnique` then threw
/// the repeats away: the ledger came back holding page 1 and nothing else.
@MainActor
final class ActivityReconcileCursorTests: XCTestCase {
    func testReconcileRewalksEveryLoadedPageWithThatPagesOwnCursor() async {
        let stub = ActivityBalancesStub()
        let viewModel = ActivityViewModel(
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: stub.load
            )
        )

        await viewModel.fetchObligations()
        await viewModel.loadNextPage()
        await viewModel.loadNextPage()
        XCTAssertEqual(viewModel.obligations.map(\.id), [30, 29, 28, 27, 26, 25])

        let cursorsBeforeReconcile = await stub.payCursors().count
        await viewModel.reconcileAfterQuickPay()

        // Page one asks with no cursor, page two from the oldest row page one
        // returned, page three from the oldest of the two pages before it.
        let allCursors = await stub.payCursors()
        XCTAssertEqual(Array(allCursors.dropFirst(cursorsBeforeReconcile)), [nil, 29, 27])
        // …so the middle of the ledger survives a reconcile.
        XCTAssertEqual(viewModel.obligations.map(\.id), [30, 29, 28, 27, 26, 25])
    }
}

/// Serves `GET /me/balances` as a keyset walk: each page is decided by the
/// `before_id` it was asked with, so a request that carries the wrong cursor gets
/// the wrong page rather than quietly getting away with it.
private actor ActivityBalancesStub {
    private var recorded: [(type: String, beforeId: Int?)] = []

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url,
              url.path.hasSuffix("/me/balances"),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw URLError(.unsupportedURL)
        }
        let type = components.queryItems?.first(where: { $0.name == "type" })?.value ?? "pay"
        let beforeId = Int(
            components.queryItems?.first(where: { $0.name == "before_id" })?.value ?? ""
        )
        recorded.append((type: type, beforeId: beforeId))

        let json: String
        if type == "receive" {
            json = Self.page(type: "receive", obligationIds: [], hasMore: false)
        } else {
            switch beforeId {
            case .none:
                json = Self.page(type: "pay", obligationIds: [30, 29], hasMore: true)
            case .some(29):
                json = Self.page(type: "pay", obligationIds: [28, 27], hasMore: true)
            case .some(27):
                json = Self.page(type: "pay", obligationIds: [26, 25], hasMore: false)
            default:
                json = Self.page(type: "pay", obligationIds: [], hasMore: false)
            }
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

    func payCursors() -> [Int?] {
        recorded.filter { $0.type == "pay" }.map { $0.beforeId }
    }

    private static func page(type: String, obligationIds: [Int], hasMore: Bool) -> String {
        let items = obligationIds.map { id in
            #"{"obligation_id":\#(id),"type":"\#(type)","title":"Trip","amount":"10000.00","currency_code":"UZS","source":{"type":3,"id":12,"title":"Trip"},"amounts":{"total":"10000.00","paid":"0.00","remaining":"10000.00"},"created_at":"2026-08-01T10:00:00+00:00"}"#
        }.joined(separator: ",")
        return #"{"data":{"type":"\#(type)","items":[\#(items)],"has_more":\#(hasMore)}}"#
    }
}

/// The group screen's mutating commands used to gate on `isLoading`, which is the
/// long background READ's flag — so a leave tapped during a refresh was dropped
/// before the request was ever issued and the caller reported a generic failure.
@MainActor
final class GroupDetailCommandGateTests: XCTestCase {
    func testLeavingIsNotDroppedWhileTheGroupRefreshIsStillRunning() async {
        let stub = GroupDetailStub()
        let viewModel = Self.viewModel(stub: stub)

        let refresh = Task { await viewModel.fetchGroupDetails() }
        await stub.waitForHeldSnapshot()
        XCTAssertTrue(viewModel.isLoading, "the refresh has to be in flight for this to mean anything")

        let left = await viewModel.leaveGroup()

        XCTAssertTrue(left)
        let mutations = await stub.mutations()
        XCTAssertEqual(mutations.count, 1)
        XCTAssertTrue(mutations.first?.hasSuffix("/groups/1/leave") == true)

        await stub.failHeldSnapshot()
        await refresh.value
    }

    /// `GET /groups/{group}/expense-bundles` is unpaginated, so a full-looking
    /// page is not evidence of a second one: paging it fired an identical GET the
    /// moment a group reached 40 bundles.
    func testAFullBundleListIsReadInOneRequest() async {
        let stub = GroupDetailStub(bundleCount: 40)
        let viewModel = Self.viewModel(stub: stub)

        await viewModel.fetchBundles()

        XCTAssertEqual(viewModel.bundles.count, 40)
        let bundleRequests = await stub.bundleRequestCount()
        XCTAssertEqual(bundleRequests, 1)
        XCTAssertNil(viewModel.errorMessage)
    }

    private static func viewModel(stub: GroupDetailStub) -> GroupDetailViewModel {
        GroupDetailViewModel(
            groupId: 1,
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: stub.load
            )
        )
    }
}

/// Holds `GET /groups/1` open so a command can be attempted while the screen's
/// background read is genuinely outstanding, and counts the bundle GETs.
private actor GroupDetailStub {
    private let bundleCount: Int
    private var snapshotContinuation: CheckedContinuation<Data, Error>?
    private var snapshotWaiters: [CheckedContinuation<Void, Never>] = []
    private var bundleRequests = 0
    private var recordedMutations: [String] = []

    init(bundleCount: Int = 0) {
        self.bundleCount = bundleCount
    }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let method = request.httpMethod ?? "GET"
        let data: Data

        if method == "POST" {
            recordedMutations.append(url.path)
            data = Data("{}".utf8)
        } else if url.path.hasSuffix("/expense-bundles") {
            bundleRequests += 1
            data = Data(Self.bundlePage(count: bundleCount).utf8)
        } else if url.path.hasSuffix("/groups/1") {
            data = try await withCheckedThrowingContinuation { continuation in
                snapshotContinuation = continuation
                let waiters = snapshotWaiters
                snapshotWaiters = []
                waiters.forEach { $0.resume() }
            }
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

    func waitForHeldSnapshot() async {
        guard snapshotContinuation == nil else { return }
        await withCheckedContinuation { continuation in
            snapshotWaiters.append(continuation)
        }
    }

    func failHeldSnapshot() {
        snapshotContinuation?.resume(throwing: URLError(.timedOut))
        snapshotContinuation = nil
    }

    func mutations() -> [String] {
        recordedMutations
    }

    func bundleRequestCount() -> Int {
        bundleRequests
    }

    private static func bundlePage(count: Int) -> String {
        let rows = (0..<count).map { index in
            #"{"id":\#(index + 1),"group_id":1,"creator_id":5,"title":"Bundle \#(index + 1)","status":1,"created_at":"2026-07-01T10:00:00+00:00"}"#
        }.joined(separator: ",")
        return #"{"data":[\#(rows)]}"#
    }
}

/// A record's attachment roster that failed to load is not an empty roster. The
/// catch used to swallow everything but 404/405, leaving a record that HAS
/// evidence photos rendering an empty gallery with the add button armed.
@MainActor
final class RecordAttachmentsLoadFailureTests: XCTestCase {
    func testAServerFailureSaysSoAndLeavesTheRosterUnread() async {
        let model = Self.model(statusCode: 500)

        await model.loadInitial()

        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.hasLoaded, "an unread roster must not gate the picker open")
        XCTAssertFalse(model.isUnavailable, "a 500 is not the feature missing")
        XCTAssertTrue(model.attachments.isEmpty)
    }

    /// The availability latch keeps its silence: 404/405 is "these routes are not
    /// deployed", which takes the whole section off screen rather than banner it.
    func testAMissingRouteStaysSilentAndLatchesTheSectionOff() async {
        let model = Self.model(statusCode: 404)

        await model.loadInitial()

        XCTAssertNil(model.errorMessage)
        XCTAssertTrue(model.hasLoaded)
        XCTAssertTrue(model.isUnavailable)
    }

    /// The regression the banner's Retry closes. Not-yet-read now also hides the
    /// add tile, so one timed-out GET on a record that really has no photos took
    /// the upload path away for the whole visit. `loadInitial` must therefore stay
    /// re-enterable after a failure, and must clear its OWN sentence — otherwise
    /// the attempt that finally read the roster leaves the failure's words sitting
    /// over a gallery that loaded.
    func testAFailedLoadIsRetryableInPlaceAndClearsItsOwnMessage() async {
        let stub = RecordAttachmentsSequenceStub(statuses: [500, 200])
        let model = Self.model(stub: stub)

        await model.loadInitial()

        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.hasLoaded)

        // What the banner's Retry does.
        await model.loadInitial()

        let callCount = await stub.loadCount()
        XCTAssertEqual(callCount, 2, "the retry must not be swallowed by the one-shot guard")
        XCTAssertTrue(model.hasLoaded)
        XCTAssertFalse(model.isUnavailable)
        XCTAssertNil(model.errorMessage, "the failed attempt's sentence must not outlive the load that fixed it")
        XCTAssertEqual(model.attachments.count, 1)
        XCTAssertTrue(
            model.hasLoaded && model.attachments.count < RecordAttachmentsModel.perRecordLimit,
            "the add tile's own predicate has to answer true again once the retry succeeds"
        )
    }

    /// …and once the roster IS read the load is spent, which is exactly why the
    /// banner offers Retry only while `hasLoaded` is false: an upload failure's
    /// sentence would otherwise carry a button that fires nothing and clears
    /// nothing. The clear living below the guard is what keeps that sentence.
    func testOnceTheRosterIsReadAFurtherLoadIsSwallowedAndKeepsAnUploadsMessage() async {
        let stub = RecordAttachmentsSequenceStub(statuses: [200])
        let model = Self.model(stub: stub)

        await model.loadInitial()
        XCTAssertTrue(model.hasLoaded)

        // Stands in for a failed upload/delete writing into the same slot.
        model.errorMessage = "upload failed"
        await model.loadInitial()

        let callCount = await stub.loadCount()
        XCTAssertEqual(callCount, 1)
        XCTAssertEqual(model.errorMessage, "upload failed")
    }

    private static func model(statusCode: Int) -> RecordAttachmentsModel {
        RecordAttachmentsModel(
            attachableType: .debt,
            attachableId: 7,
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: RecordAttachmentsStub(statusCode: statusCode).load
            )
        )
    }

    private static func model(stub: RecordAttachmentsSequenceStub) -> RecordAttachmentsModel {
        RecordAttachmentsModel(
            attachableType: .debt,
            attachableId: 7,
            apiClient: APIClient(
                tokenStore: CashPaymentRecoveryTokenStore(token: "token"),
                dataLoader: stub.load
            )
        )
    }
}

/// Answers `GET /attachments` with one status per call, so a test can spell out
/// "failed, then asked again".
private actor RecordAttachmentsSequenceStub {
    private var statuses: [Int]
    private var calls = 0

    init(statuses: [Int]) {
        self.statuses = statuses
    }

    func loadCount() -> Int { calls }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        calls += 1
        let statusCode = statuses.isEmpty ? 200 : statuses.removeFirst()
        guard let url = request.url,
              let response = HTTPURLResponse(
                  url: url,
                  statusCode: statusCode,
                  httpVersion: nil,
                  headerFields: ["Content-Type": "application/json"]
              ) else {
            throw URLError(.badServerResponse)
        }
        let body = (200...299).contains(statusCode)
            ? #"{"data":[{"id":9,"owner_id":10,"attachable_type":"debt","attachable_id":7,"mime":"image/jpeg"}]}"#
            : #"{"code":"server_error","message":"Server Error"}"#
        return (Data(body.utf8), response)
    }
}

/// Answers `GET /attachments` with one chosen HTTP status.
private actor RecordAttachmentsStub {
    private let statusCode: Int

    init(statusCode: Int) {
        self.statusCode = statusCode
    }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url,
              let response = HTTPURLResponse(
                  url: url,
                  statusCode: statusCode,
                  httpVersion: nil,
                  headerFields: ["Content-Type": "application/json"]
              ) else {
            throw URLError(.badServerResponse)
        }
        return (Data(#"{"code":"server_error","message":"Server Error"}"#.utf8), response)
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

/// A money thread pushes every record kind through ONE `navigationDestination`, so
/// a second in-thread push swaps the target under a leaf detail view SwiftUI has
/// every reason to keep alive: the presented `Bool` never moves, and `.debt` →
/// `.debt` stays the same branch. The leaf then shows record A's loaded snapshot
/// while its Pay button reads the live id — money aimed at the wrong record.
/// `.id(detailNavigationTarget?.id)` is what forces the rebuild, so the identity
/// it reads has to separate every record a thread can push.
final class MoneyChatDetailNavigationIdentityTests: XCTestCase {
    func testEveryPushableGroupRecordCarriesItsOwnStableIdentity() {
        typealias Target = GroupDetailChatView.DetailNavigationTarget

        // Re-pushing what is already on screen must NOT tear the leaf down.
        XCTAssertEqual(Target.debt(41).id, Target.debt(41).id)

        // A different record of the same kind is the case that mis-aimed the pay.
        XCTAssertNotEqual(Target.debt(41).id, Target.debt(42).id)
        XCTAssertNotEqual(Target.expense(41).id, Target.expense(42).id)
        XCTAssertNotEqual(Target.bundle(41).id, Target.bundle(42).id)

        // Ids are per-table, so a debt, an expense and a bundle numbered alike are
        // three different screens and must not share one identity.
        XCTAssertEqual(
            Set([Target.debt(41), Target.expense(41), Target.bundle(41)].map(\.id)).count,
            3
        )
    }

    func testEveryPushablePairRecordCarriesItsOwnStableIdentity() {
        typealias Target = PairChatView.DetailNavigationTarget

        XCTAssertEqual(Target.expense(41).id, Target.expense(41).id)
        XCTAssertNotEqual(Target.debt(41).id, Target.debt(42).id)
        XCTAssertEqual(
            Set([Target.debt(41), Target.expense(41), Target.consolidation(41)].map(\.id)).count,
            3
        )
    }

    /// Why the identity is load-bearing at all: retargeting leaves the presented
    /// flag exactly where it was, so nothing about the `Bool` tells SwiftUI the
    /// pushed screen changed.
    func testRetargetingLeavesThePresentedFlagUntouched() {
        var target: GroupDetailChatView.DetailNavigationTarget? = .debt(41)
        let isPresented = MoneyChatNavigationSupport.detailNavigationBinding(
            target: Binding(get: { target }, set: { target = $0 })
        )

        XCTAssertTrue(isPresented.wrappedValue)
        target = .debt(42)
        XCTAssertTrue(isPresented.wrappedValue)

        // …and a real dismissal still clears the target, so the next push starts
        // from nothing rather than replaying the record just popped.
        isPresented.wrappedValue = false
        XCTAssertNil(target)
    }
}
