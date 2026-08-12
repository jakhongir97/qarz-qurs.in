import XCTest
@testable import Qarz_Qurs

/// §5's receipts contract, pinned where getting it wrong costs money: the
/// status enum that deliberately differs from CashPaymentRequest's, the
/// lenient decode, the availability discipline, and the intent fingerprint.
final class CashReceiptDecodingTests: XCTestCase {

    private func decode(_ json: String) throws -> CashReceipt {
        try JSONDecoder().decode(CashReceipt.self, from: Data(json.utf8))
    }

    func testReceiptDecodesTheWireShape() throws {
        let receipt = try decode("""
        {"id":5,"receiver_id":11,"payer_id":12,"amount_minor":30000000,
         "currency":"UZS","status":1,"expires_at":"2026-08-15T09:00:00Z",
         "created_at":"2026-08-12T09:00:00Z","receiver_name":"Karim"}
        """)

        XCTAssertEqual(receipt.status, .pending)
        XCTAssertTrue(receipt.isAwaitingPayer)
        XCTAssertFalse(receipt.isTerminal)
        XCTAssertEqual(receipt.amountMinor, 30_000_000)
    }

    /// The §4.1 enum is its own: 3 is DISPUTED here while 3 is CANCELLED on
    /// CashPaymentRequest. The two must never share a mapping.
    func testStatusIntegersMatchTheReceiptEnumNotTheCashRequestOne() throws {
        XCTAssertEqual(try decode(#"{"id":1,"status":2}"#).status, .confirmed)
        XCTAssertEqual(try decode(#"{"id":1,"status":3}"#).status, .disputed)
        XCTAssertEqual(try decode(#"{"id":1,"status":4}"#).status, .autoFinalized)
    }

    /// Forward-compat (§1.5): an unknown status is nil, never a throw, and is
    /// neither actionable nor terminal.
    func testUnknownStatusIsInertNotActionable() throws {
        let receipt = try decode(#"{"id":1,"status":9}"#)
        XCTAssertNil(receipt.status)
        XCTAssertFalse(receipt.isAwaitingPayer)
        XCTAssertFalse(receipt.isTerminal)
    }

    func testPageDropsOnlyTheBadRow() throws {
        let page = try JSONDecoder().decode(CashReceiptsPage.self, from: Data("""
        {"items":[{"id":1,"status":1},{"no_id":true},{"id":3,"status":2}],
         "has_more":true}
        """.utf8))
        XCTAssertEqual(page.items.map(\.id), [1, 3])
        XCTAssertTrue(page.hasMore)
    }

    /// Receipts are a UGC surface like every other: names and the recorder's
    /// note pass the ONE masking registry at decode time. The money stays —
    /// a block hides words, never a confirm/dispute card — but under the
    /// placeholder, and the wire sentinel never reaches a label.
    func testReceiptMasksBlockedAuthorsAndSentinels() throws {
        // Masking is PER AUTHOR, not per row (§13.8). A receipt carries text
        // from both sides: the names, and `note` — which is the DISPUTE reason
        // and therefore the PAYER's words, because `POST /receipts/{id}/dispute`
        // is payer-only (§0.0.19). This test used to block the receiver and
        // expect `note` masked, which would have hidden the payer's own words
        // from the payer while leaving a blocked payer's words on screen.
        BlockedContentMasking.Registry.replace(with: [45])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        // Receiver blocked: their name goes, the payer's note stays.
        let receiverBlocked = try decode(
            #"{"id":1,"receiver_id":45,"payer_id":9,"receiver_name":"Slur","payer_name":"Anvar","note":"cash never arrived"}"#
        )
        XCTAssertNotEqual(receiverBlocked.receiverName, "Slur")
        XCTAssertEqual(receiverBlocked.payerName, "Anvar")
        XCTAssertEqual(
            receiverBlocked.note,
            "cash never arrived",
            "the dispute note is the payer's; blocking the receiver must not hide it"
        )

        // Payer blocked: now the note goes, and the receiver's name stays.
        let payerBlocked = try decode(
            #"{"id":2,"receiver_id":9,"payer_id":45,"receiver_name":"Anvar","payer_name":"Slur","note":"abuse"}"#
        )
        XCTAssertEqual(payerBlocked.receiverName, "Anvar")
        XCTAssertNotEqual(payerBlocked.payerName, "Slur")
        XCTAssertNotEqual(payerBlocked.note, "abuse")

        let allocation = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":100,"allocations":[{"obligation_id":7,"title":"[content_hidden_blocked]"}]}"#.utf8
        )).allocations.first
        XCTAssertNotEqual(allocation?.title, "[content_hidden_blocked]")
    }

    func testPreviewToleratesBothEnvelopes() throws {
        let bare = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":100,"allocations":[{"obligation_id":7,"amount_minor":100}]}"#.utf8
        ))
        XCTAssertEqual(bare.allocations.count, 1)

        let wrapped = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"data":{"amount_minor":100,"allocations":[{"obligation_id":7,"amount_minor":100}]}}"#.utf8
        ))
        XCTAssertEqual(wrapped.allocations.first?.obligationId, 7)
    }

    /// The five-filter fingerprint discipline: same form + same payload = one
    /// intent; any changed field or a new form is a new intent.
    func testCreateIntentFingerprint() {
        let base = CreateCashReceiptRequest(
            counterpartyUserId: 45, amountMinor: 100, scopeType: 2, scopeId: 9
        )
        XCTAssertEqual(base.intent(formToken: "f1"), base.intent(formToken: "f1"))
        XCTAssertNotEqual(base.intent(formToken: "f1"), base.intent(formToken: "f2"))

        var different = base
        different.scopeId = 10
        XCTAssertNotEqual(base.intent(formToken: "f1"), different.intent(formToken: "f1"))
    }

    /// `pending_receipt` decodes off the balance row and stays nil when the
    /// server predates it — the §5 balance-honesty marker is wire-only.
    func testBalanceItemDecodesPendingReceipt() throws {
        let marked = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"pay","pending_receipt":true}"#.utf8
        ))
        XCTAssertEqual(marked.pendingReceipt, true)

        let absent = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"pay"}"#.utf8
        ))
        XCTAssertNil(absent.pendingReceipt)
    }
}

/// The store's availability discipline and payer-side filtering.
@MainActor
final class CashReceiptsStoreTests: XCTestCase {

    private func makeStore(
        status: @escaping (String) -> Int,
        body: @escaping (String) -> String
    ) -> (CashReceiptsStore, String) {
        let suiteName = "CashReceiptsStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let tokenStore = ReceiptTestTokenStore()
        let client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status(path), httpVersion: nil, headerFields: nil
            )!
            return (Data(body(path).utf8), response)
        }
        return (
            CashReceiptsStore(
                apiClient: client,
                idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
            ),
            suiteName
        )
    }

    func testMissingRoutesAreUnavailableNotAnError() async {
        let (store, suite) = makeStore(
            status: { _ in 404 },
            body: { _ in #"{"message":"Not Found"}"# }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertTrue(store.isUnavailable)
        XCTAssertFalse(store.isAvailable)
        XCTAssertNil(store.errorMessage)
    }

    func testPendingInboxFiltersToThePayerOnly() async {
        let (store, suite) = makeStore(
            status: { _ in 200 },
            body: { _ in """
            {"items":[
                {"id":1,"receiver_id":11,"payer_id":12,"status":1},
                {"id":2,"receiver_id":12,"payer_id":11,"status":1},
                {"id":3,"receiver_id":11,"payer_id":12,"status":2}],
             "has_more":false}
            """ }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        // User 12 owes: only the PENDING receipt naming them as payer is an ask.
        XCTAssertEqual(store.pendingReceipts(payerId: 12).map(\.id), [1])
        XCTAssertEqual(store.pendingReceipts(payerId: 11).map(\.id), [2])
        XCTAssertTrue(store.pendingReceipts(payerId: nil).isEmpty)
    }
}

private final class ReceiptTestTokenStore: SessionTokenStore {
    private var token: String? = "token"
    var isLoggedIn: Bool { token != nil }
    func saveToken(_ token: String) -> Bool { self.token = token; return true }
    func getToken() -> String? { token }
    func clearToken() { token = nil }
}

/// §10's scope-less push channel: only the three receipt event types resolve,
/// and only when the scoped resolver has already refused.
final class ActivityPushDestinationTests: XCTestCase {

    func testReceiptEventTypesResolve() {
        for type in ["receipt_recorded", "receipt_disputed", "receipt_finalized"] {
            let destination = ScopeContextResolver.resolveActivityDestination(
                fromUserInfo: ["data": ["type": type, "at": "2026-08-12T10:00:00Z"]]
            )
            XCTAssertEqual(destination?.eventType, type)
        }
    }

    /// An unknown scope-less type stays unroutable — never yank the user to a
    /// tab that cannot explain why.
    func testUnknownAndScopedTypesDoNotResolve() {
        XCTAssertNil(ScopeContextResolver.resolveActivityDestination(
            fromUserInfo: ["data": ["type": "mystery_event"]]
        ))
        XCTAssertNil(ScopeContextResolver.resolveActivityDestination(
            fromUserInfo: ["data": ["pair_id": 3, "type": "expense.created"]]
        ))
        XCTAssertNil(ScopeContextResolver.resolveActivityDestination(fromUserInfo: [:]))
    }

    /// A receipt push that DID carry a scope routes as a chat push, not as an
    /// activity one — the scoped resolver wins by construction (the activity
    /// resolve is only consulted after it returns nil), so the fingerprint
    /// dedupe maps never double-handle one event.
    func testScopedReceiptPushStillResolvesAsChatRoute() {
        let userInfo: [AnyHashable: Any] = [
            "data": ["type": "receipt_recorded", "pair_id": 7]
        ]
        XCTAssertNotNil(ScopeContextResolver.resolvePushRoute(fromUserInfo: userInfo))
        // The activity resolver would also match on type; the manager's order
        // (scoped first) is what keeps this single-routed.
        XCTAssertNotNil(ScopeContextResolver.resolveActivityDestination(fromUserInfo: userInfo))
    }

    func testFingerprintSeparatesEventsByTimeAndType() {
        let first = ActivityPushDestination(eventType: "receipt_recorded", occurredAt: "t1")
        let repeatDelivery = ActivityPushDestination(eventType: "receipt_recorded", occurredAt: "t1")
        let later = ActivityPushDestination(eventType: "receipt_recorded", occurredAt: "t2")

        XCTAssertEqual(first.fingerprint, repeatDelivery.fingerprint)
        XCTAssertNotEqual(first.fingerprint, later.fingerprint)
    }
}

/// §11.1's wire contract: the nullable void_request decodes leniently and its
/// absence renders nothing — the availability gate IS the payload.
final class DebtVoidRequestTests: XCTestCase {

    func testDebtDecodesTheVoidRequest() throws {
        let debt = try JSONDecoder().decode(Debt.self, from: Data("""
        {"id":9,"title":"Rent","void_request":
          {"id":3,"requested_by":11,"status":1,"created_at":"2026-08-12T09:00:00Z"}}
        """.utf8))
        XCTAssertEqual(debt.voidRequest?.status, .pending)
        XCTAssertEqual(debt.voidRequest?.requestedBy, 11)
    }

    func testAbsentAndMalformedVoidRequestsCostNothing() throws {
        let absent = try JSONDecoder().decode(Debt.self, from: Data(
            #"{"id":9,"title":"Rent"}"#.utf8
        ))
        XCTAssertNil(absent.voidRequest)

        // A malformed object must cost the field, never the debt (§19.1).
        let malformed = try JSONDecoder().decode(Debt.self, from: Data(
            #"{"id":9,"title":"Rent","void_request":"corrupted"}"#.utf8
        ))
        XCTAssertNil(malformed.voidRequest)
    }

    /// The §9.1 integers: 1 PENDING, 2 DECLINED, 3 CONFIRMED — and unknown
    /// values decode to nil, which the UI treats as act-on-nothing.
    func testStatusIntegers() throws {
        func status(_ raw: Int) throws -> DebtVoidRequest.Status? {
            try JSONDecoder().decode(DebtVoidRequest.self, from: Data(
                #"{"id":1,"requested_by":2,"status":\#(raw)}"#.utf8
            )).status
        }
        XCTAssertEqual(try status(1), .pending)
        XCTAssertEqual(try status(2), .declined)
        XCTAssertEqual(try status(3), .confirmed)
        XCTAssertNil(try status(9))
    }
}

/// §11.2's honesty gate: only rows the server itself filed as settled enter
/// the archive.
final class SettledArchiveTests: XCTestCase {

    func testSettledAtDecodesAndGates() throws {
        let filed = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"receive","settled_at":"2026-08-01T10:00:00Z"}"#.utf8
        ))
        XCTAssertNotNil(filed.settledAt)

        let open = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":2,"type":"receive"}"#.utf8
        ))
        XCTAssertNil(open.settledAt)
    }

    /// A forgiven obligation closes with `settled_at` STILL NULL, because no
    /// money moved (§0.0.6) — and §0.0.20 files forgiven and voided obligations
    /// in this archive all the same, since it answers "is this over?", not "how
    /// did it end?".
    ///
    /// This test used to assert the opposite: that a row without `settled_at`
    /// was dropped and the drop announced. That guard predated the server
    /// honouring `state=settled`, and once it did, the guard discarded exactly
    /// the rows the archive had just been extended to show — then reported
    /// itself unavailable for having done so.
    @MainActor
    func testArchiveKeepsForgivenRowsThatCarryNoSettledAt() async {
        let tokenStore = ReceiptTestTokenStore()
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            // What a forgiven obligation looks like: filed under state=settled,
            // carrying created_at, and no settled_at because nothing was paid.
            return (Data(#"{"data":{"type":"receive","items":[{"obligation_id":5,"type":"receive","created_at":"2026-08-12T10:00:00+00:00"}]}}"#.utf8), response)
        }
        let model = SettledArchiveModel(apiClient: client)

        await model.loadInitial()

        XCTAssertFalse(
            model.items.isEmpty,
            "a forgiven obligation carries no settled_at and still belongs in the archive"
        )
        XCTAssertNil(model.errorMessage, "keeping the row is not an error condition")
    }

    @MainActor
    func testArchiveKeepsMarkedRowsNewestFirst() async {
        let tokenStore = ReceiptTestTokenStore()
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (Data("""
            {"data":{"type":"receive","items":[
                {"obligation_id":1,"type":"receive","settled_at":"2026-08-01T10:00:00Z"},
                {"obligation_id":2,"type":"receive","settled_at":"2026-08-10T10:00:00Z"}]}}
            """.utf8), response)
        }
        let model = SettledArchiveModel(apiClient: client)

        await model.loadInitial()

        XCTAssertEqual(model.items.count, 4)
        // Newest settlement first.
        XCTAssertEqual(model.items.first?.settledAt, "2026-08-10T10:00:00Z")
    }

    /// The pay and receive halves are two INDEPENDENT keyset sequences over
    /// o.id. One merged cursor fed to both would jump the direction with
    /// higher ids straight past its unread settled rows — silently, in the
    /// tab whose whole job is being the complete record.
    @MainActor
    func testLoadMoreKeepsPerDirectionCursors() async {
        final class Capture: @unchecked Sendable {
            var beforeIds: [String: String] = [:]
        }
        let capture = Capture()
        let tokenStore = ReceiptTestTokenStore()
        let client = APIClient(tokenStore: tokenStore) { request in
            let comps = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
            let type = comps.queryItems?.first(where: { $0.name == "type" })?.value ?? "?"
            if let beforeId = comps.queryItems?.first(where: { $0.name == "before_id" })?.value {
                capture.beforeIds[type] = beforeId
            }
            // Far-apart id ranges: receive 1000…951, pay 100…51 — a full page
            // each, so hasMore arms for both directions.
            let base = type == "receive" ? 1000 : 100
            let items = (0..<50).map { offset in
                "{\"obligation_id\":\(base - offset),\"type\":\"\(type)\",\"settled_at\":\"2026-08-01T10:00:00Z\"}"
            }.joined(separator: ",")
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (Data("{\"data\":{\"type\":\"\(type)\",\"items\":[\(items)]}}".utf8), response)
        }
        let model = SettledArchiveModel(apiClient: client)

        await model.loadInitial()
        XCTAssertTrue(model.hasMore)

        await model.loadMore()

        // Each direction pages off ITS OWN oldest row, never the merged min.
        XCTAssertEqual(capture.beforeIds["receive"], "951")
        XCTAssertEqual(capture.beforeIds["pay"], "51")
    }
}
