import XCTest
@testable import Qarz_Qurs

/// The pair thread is the screen App Review films: it is the only surface that
/// carries the Block verb on a message-shaped row, so it is the only one where
/// "blocking should remove it from the user's feed instantly" is actually tested
/// by a reviewer's finger.
///
/// Every test here decodes with an EMPTY registry first. That is not setup
/// noise — it is the defect. Masking runs inside the `Decodable` initialisers
/// (`Models/Moderation.swift:300-310`), so a row that reached the screen before
/// the tap was decoded against a set that did not contain the blocked id, and no
/// later write to that set can reach back into the value. `PairTimelineBlockedText`
/// is what re-decides at render; these tests hold it to the decoders it mirrors.
final class PairTimelineBlockedTextTests: XCTestCase {

    override func setUp() {
        super.setUp()
        BlockedContentMasking.Registry.replace(with: [])
    }

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    private func historyItem(_ json: String) throws -> PairHistoryItem {
        try JSONDecoder().decode(PairHistoryItem.self, from: Data(json.utf8))
    }

    // MARK: - The row the reviewer long-presses

    /// The failure this file exists for: decode the row, block its author, and
    /// the already-decoded value still carries the words. The render-time rule is
    /// what puts the placeholder on screen without waiting for a fetch.
    func testARowDecodedBeforeTheBlockIsSuppressedAtRender() throws {
        let item = try historyItem(#"""
        {"type":"debt","id":41,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"you are a thief","creator_id":45,"amount":"250000.00",
         "currency_code":"UZS","status":2,"content_hidden":false}
        """#)

        // Decoded before the tap, so the decoder could not have masked it.
        XCTAssertEqual(item.title, "you are a thief")

        // The tap. `ModerationStore.applyBlockedIds` mirrors here first.
        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(item.title, "you are a thief", "the decoded value cannot repair itself")
        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
    }

    /// Rule 14, on the row that carries a sum: a block hides words, never money.
    /// The render-time rule returns a title and touches nothing else, so the
    /// amount, its currency, the status and the row's identity survive a block
    /// byte for byte.
    func testSuppressingARowLeavesItsMoneyIntact() throws {
        let item = try historyItem(#"""
        {"type":"debt","id":41,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"you are a thief","creator_id":45,"amount":"250000.00",
         "currency_code":"UZS","status":2,"direction":"they_owe_me",
         "due_date":"2026-09-01","content_hidden":false}
        """#)

        let amount = item.amount
        let currencyCode = item.currencyCode
        let status = item.status
        let direction = item.direction
        let dueDate = item.dueDate

        BlockedContentMasking.Registry.replace(with: [45])
        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)

        XCTAssertEqual(item.amount, amount)
        XCTAssertNotNil(item.amount)
        XCTAssertEqual(item.currencyCode, currencyCode)
        XCTAssertEqual(item.status, status)
        XCTAssertEqual(item.direction, direction)
        XCTAssertEqual(item.dueDate, dueDate)
        XCTAssertEqual(item.id, 41)
    }

    /// A block must never blank the viewer's own words. Blocking the
    /// counterparty leaves every row the reader wrote reading exactly as they
    /// typed it — including on the thread where they took the block.
    func testTheReadersOwnRowIsNeverSuppressed() throws {
        let item = try historyItem(#"""
        {"type":"expense","id":42,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"Taxi to the airport","creator_id":7,"amount":"45000.00",
         "currency_code":"UZS","status":1,"content_hidden":false}
        """#)

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(PairTimelineBlockedText.title(of: item), "Taxi to the airport")
    }

    /// An empty title stays empty so the card's type-based fallback still runs.
    /// `Models/Pair.swift:483-485` makes the same exception, and for the same
    /// reason: a cash handover carries no title at all, and a redaction notice in
    /// that slot would claim words were hidden that were never typed.
    func testATitlelessRowKeepsItsFallbackRatherThanAPlaceholder() throws {
        let item = try historyItem(#"""
        {"type":"cash_payment_request","id":43,"event_at":"2026-08-06T10:00:00+00:00",
         "payer_id":45,"receiver_id":7,"status":1,"amount":"90000.00","currency_code":"UZS"}
        """#)

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertTrue(PairTimelineBlockedText.title(of: item).isEmpty)
    }

    /// Consolidation rows carry no `creator_id` — `GetPairHistoryAction.php:286-287`
    /// sends `requester_id` instead — so the render rule has to fall through to it
    /// exactly as `PairHistoryItem.authorId` does. Without that, the one row type
    /// that summarizes every other debt in the thread would never suppress.
    func testAConsolidationRowIsAttributedToItsRequester() throws {
        let item = try historyItem(#"""
        {"type":"obligation_consolidation","id":44,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"pay up or else","requester_id":45,"reviewer_id":7,
         "target_amount":"600000.00","target_currency_code":"UZS","content_hidden":false}
        """#)

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
        XCTAssertNotNil(item.targetAmount, "the consolidated total is money and stays")
    }

    /// The server's own flag still counts on its own. A row the server masked
    /// arrives as the sentinel, and contract rule 13 is that the literal must
    /// never reach a label — the render pass must not undo that.
    func testTheServerSentinelNeverSurvivesTheRenderPass() throws {
        let item = try historyItem(#"""
        {"type":"debt","id":45,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"[content_hidden_blocked]","creator_id":45,"amount":"250000.00",
         "currency_code":"UZS","status":2,"content_hidden":true}
        """#)

        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
        XCTAssertNotEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.sentinel)
    }

    // MARK: - Consolidation rows and the row flag the server ORs

    /// The server folds two authors into one `content_hidden` on consolidation
    /// rows — requester (title) OR reviewer (rejection_reason) — and raises it
    /// even when the reviewer's field is null. So on any consolidation row in a
    /// pair with a block, trusting the flag masks the REQUESTER'S OWN title from
    /// them, on the screen a reviewer films right after tapping Block. The
    /// requester's words must survive: the flag was about somebody else's.
    func testAConsolidationRowFlaggedForTheOtherPartyKeepsTheRequestersOwnTitle() throws {
        // The reader (id 7) proposed the consolidation, then blocked the
        // reviewer (id 45). The server raises the row flag because the
        // reviewer's rejection_reason is maskable — the title is not theirs.
        BlockedContentMasking.Registry.replace(with: [45])
        let item = try historyItem(#"""
        {"type":"obligation_consolidation","id":46,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"Consolidate January debts","requester_id":7,"reviewer_id":45,
         "target_amount":"600000.00","target_currency_code":"UZS","content_hidden":true}
        """#)

        XCTAssertEqual(item.title, "Consolidate January debts", "decode must not trust the row flag here")
        XCTAssertEqual(
            PairTimelineBlockedText.title(of: item),
            "Consolidate January debts",
            "render must apply the same exception the decoder does"
        )
    }

    /// The exception must not over-loosen: a consolidation whose REQUESTER the
    /// reader blocked still suppresses, by the author rule alone.
    func testAConsolidationRowByABlockedRequesterStillSuppresses() throws {
        BlockedContentMasking.Registry.replace(with: [45])
        let item = try historyItem(#"""
        {"type":"obligation_consolidation","id":47,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"pay up or else","requester_id":45,"reviewer_id":7,
         "target_amount":"600000.00","target_currency_code":"UZS","content_hidden":true}
        """#)

        XCTAssertEqual(item.title, BlockedContentMasking.placeholder)
        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
    }

    /// And the server keeps its own reach: when the REQUESTER is hidden
    /// server-side their title arrives AS the sentinel, which must still render
    /// as the placeholder — the row flag was never the load-bearing signal.
    func testAServerMaskedConsolidationTitleStillRendersThePlaceholder() throws {
        let item = try historyItem(#"""
        {"type":"obligation_consolidation","id":48,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"[content_hidden_blocked]","requester_id":45,"reviewer_id":7,
         "target_amount":"600000.00","target_currency_code":"UZS","content_hidden":true}
        """#)

        XCTAssertEqual(item.title, BlockedContentMasking.placeholder)
        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
    }

    /// The unchanged half, held in place: on single-author rows the row flag
    /// alone still masks, exactly as before the consolidation exception.
    func testASingleAuthorRowStillTrustsTheServerFlagAlone() throws {
        let item = try historyItem(#"""
        {"type":"debt","id":49,"event_at":"2026-08-06T10:00:00+00:00",
         "title":"some words","creator_id":45,"amount":"250000.00",
         "currency_code":"UZS","status":2,"content_hidden":true}
        """#)

        XCTAssertEqual(item.title, BlockedContentMasking.placeholder)
        XCTAssertEqual(PairTimelineBlockedText.title(of: item), BlockedContentMasking.placeholder)
    }

    // MARK: - One bad row must not kill the thread

    /// The merged timeline is the thread's single source (handoff §5.4), and
    /// every other money list already decodes leniently. A row this build cannot
    /// read — here an `id` that is an object — costs that row, not the screen.
    func testOneUndecodableRowCostsItselfNotTheWholeTimeline() throws {
        let response = try JSONDecoder().decode(PairHistoryResponse.self, from: Data(#"""
        {"data":[
          {"type":"debt","id":41,"event_at":"2026-08-06T10:00:00+00:00",
           "title":"Lunch","creator_id":7,"amount":"45000.00",
           "currency_code":"UZS","status":2,"content_hidden":false},
          {"type":"debt","id":{"broken":true},"event_at":"2026-08-06T10:05:00+00:00",
           "title":"Corrupt","creator_id":7,"content_hidden":false},
          {"type":"debt","id":43,"event_at":"2026-08-06T10:10:00+00:00",
           "title":"Taxi","creator_id":7,"amount":"30000.00",
           "currency_code":"UZS","status":2,"content_hidden":false}
        ]}
        """#.utf8))

        XCTAssertEqual(response.data.map(\.id), [41, 43])
    }

    /// `event_at` is a hint the row can live without: `stableId` already treats
    /// it as optional, so a null or absent timestamp must not take the row down.
    func testARowWithoutATimestampStillDecodes() throws {
        let item = try historyItem(#"""
        {"type":"debt","id":50,"event_at":null,
         "title":"Lunch","creator_id":7,"amount":"45000.00",
         "currency_code":"UZS","status":2,"content_hidden":false}
        """#)

        XCTAssertNil(item.eventAt)
        XCTAssertEqual(item.id, 50)
    }

    // MARK: - `failure_reason`: the one free-text field with no server defence

    private func cashRequest(_ json: String) throws -> CashPaymentRequest {
        try JSONDecoder().decode(CashPaymentRequest.self, from: Data(json.utf8))
    }

    /// A dispute records the RECEIVER's sentence
    /// (`DisputeCashPaymentRequestAction.php:48`), so that is who it masks
    /// against — mirroring `Models/PayExecutionModels.swift:477-486`.
    func testADisputeReasonIsAttributedToTheReceiver() throws {
        let request = try cashRequest(#"""
        {"id":50,"status":4,"payer_id":7,"receiver_id":45,
         "amount":"90000.00","currency_code":"UZS","failure_reason":"he is a liar"}
        """#)

        XCTAssertEqual(PairTimelineBlockedText.failureReasonAuthorId(of: request), 45)
    }

    /// A cancel records the PAYER's (`CancelCashPaymentRequestAction.php:48`).
    func testACancelReasonIsAttributedToThePayer() throws {
        let request = try cashRequest(#"""
        {"id":51,"status":3,"payer_id":45,"receiver_id":7,
         "amount":"90000.00","currency_code":"UZS","failure_reason":"changed my mind"}
        """#)

        XCTAssertEqual(PairTimelineBlockedText.failureReasonAuthorId(of: request), 45)
    }

    /// On a confirm the string is the server's own shortfall statement
    /// (`ConfirmCashPaymentRequestAction.php:106-109`) — a money fact, not a
    /// person's words. Rule 14: a block hides words, never money, so it is
    /// attributed to nobody and no block can suppress it.
    func testAConfirmShortfallStatementIsAttributedToNobody() throws {
        let request = try cashRequest(#"""
        {"id":52,"status":2,"payer_id":45,"receiver_id":7,
         "amount":"90000.00","currency_code":"UZS",
         "failure_reason":"Partially recorded: 40000 of 90000"}
        """#)

        XCTAssertNil(PairTimelineBlockedText.failureReasonAuthorId(of: request))
    }

    /// A status this build cannot read cannot tell the two parties apart, and
    /// free text here can only have come from one of them — so either being
    /// blocked is enough. Under-masking here would leak the app's only
    /// unscreened, unmasked free-text field (handoff §13.8.1, leak (b)).
    func testAnUnreadableStatusSuppressesForEitherParty() throws {
        let request = try cashRequest(#"""
        {"id":53,"status":99,"payer_id":45,"receiver_id":7,
         "amount":"90000.00","currency_code":"UZS","failure_reason":"unprintable"}
        """#)

        XCTAssertNil(request.status, "99 is not a status this build knows")

        BlockedContentMasking.Registry.replace(with: [45])
        XCTAssertEqual(PairTimelineBlockedText.failureReasonAuthorId(of: request), 45)

        BlockedContentMasking.Registry.replace(with: [7])
        XCTAssertEqual(PairTimelineBlockedText.failureReasonAuthorId(of: request), 7)
    }

    // MARK: - The pinned loan card

    private func borrowRequest(_ json: String) throws -> BorrowRequest {
        try JSONDecoder().decode(BorrowRequest.self, from: Data(json.utf8))
    }

    /// `creator_id` is the answer whenever the payload states it, which the live
    /// serializer always does (`Models/Obligation.swift:1412`).
    func testALoansTextIsAttributedToItsStatedCreator() throws {
        let request = try borrowRequest(#"""
        {"id":60,"kind":"borrow_request","creator_id":45,"borrower_id":45,"lender_id":7,
         "title":"lend me money you fool","note":"or else","amount":"500000.00",
         "currency_code":"UZS","status":1}
        """#)

        XCTAssertEqual(PairTimelineBlockedText.borrowTextAuthorId(of: request), 45)
    }

    /// Without `creator_id` the kind decides, because the two kinds are written
    /// by opposite parties: a `borrow_request` by the borrower asking, a
    /// `cash_loan_record` by the lender recording cash already handed over. Get
    /// this backwards and a block masks the wrong person — including, on a
    /// record, the viewer's own words.
    func testALoanWithoutACreatorFallsBackToTheKind() throws {
        let ask = try borrowRequest(#"""
        {"id":61,"kind":"borrow_request","borrower_id":45,"lender_id":7,
         "title":"lend me money","amount":"500000.00","currency_code":"UZS","status":1}
        """#)
        XCTAssertEqual(PairTimelineBlockedText.borrowTextAuthorId(of: ask), 45)

        let record = try borrowRequest(#"""
        {"id":62,"kind":"cash_loan_record","borrower_id":7,"lender_id":45,
         "title":"cash handed over","amount":"500000.00","currency_code":"UZS","status":3}
        """#)
        XCTAssertEqual(PairTimelineBlockedText.borrowTextAuthorId(of: record), 45)
    }

    /// The loan card's own money is untouched by a block, on both sides of the
    /// masking decision.
    func testSuppressingALoansTextLeavesItsAmountIntact() throws {
        let request = try borrowRequest(#"""
        {"id":63,"kind":"borrow_request","creator_id":45,"borrower_id":45,"lender_id":7,
         "title":"lend me money you fool","note":"or else","amount":"500000.00",
         "currency_code":"UZS","status":1}
        """#)

        let amount = request.amount
        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(
            BlockedContentMasking.mask(
                request.title,
                isAuthorBlocked: BlockedContentMasking.isAuthorBlocked(
                    PairTimelineBlockedText.borrowTextAuthorId(of: request)
                )
            ),
            BlockedContentMasking.placeholder
        )
        XCTAssertEqual(request.amount, amount)
        XCTAssertNotEqual(request.amount, 0)
        XCTAssertEqual(request.currencyCode, "UZS")
        XCTAssertEqual(request.status, 1)
    }

    // MARK: - The bubble the reviewer long-presses

    private func decodedMessage(_ json: String) throws -> PairMessage {
        try JSONDecoder().decode(PairMessage.self, from: Data(json.utf8))
    }

    /// The words half of the same failure, on the rows that actually carry
    /// Report. `PairMessage.init(from:)` masks at DECODE, and `loadInitial`
    /// deliberately hands every page older than the refreshed one back verbatim
    /// — so for a reader who has paged back, the sweep refetches and the slur is
    /// still on screen. The bubble re-decides at render, like every money card
    /// beside it.
    func testAMessageDecodedBeforeTheBlockIsSuppressedAtRender() throws {
        let row = try decodedMessage(#"""
        {"id":8,"pair_id":12,"sender_id":45,"body":"you are a thief",
         "created_at":"2026-08-13T10:00:00+00:00"}
        """#)

        // Decoded before the tap, so the decoder could not have masked it.
        XCTAssertEqual(row.body, "you are a thief")

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(row.body, "you are a thief", "the decoded value cannot repair itself")
        XCTAssertEqual(
            PairTimelineBlockedText.messageBody(of: row),
            BlockedContentMasking.placeholder
        )
    }

    /// A block must never blank the reader's own words — including on the thread
    /// where they took the block, which is the only place they can.
    func testTheReadersOwnMessageIsNeverSuppressed() throws {
        let row = try decodedMessage(#"""
        {"id":9,"pair_id":12,"sender_id":7,"body":"I paid you yesterday",
         "created_at":"2026-08-13T10:01:00+00:00"}
        """#)

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(PairTimelineBlockedText.messageBody(of: row), "I paid you yesterday")
    }

    /// The server's own signals keep their reach through the render pass: a body
    /// it flagged stays hidden, and contract rule 13's literal never reaches the
    /// bubble.
    func testAServerHiddenMessageBodyStillRendersThePlaceholder() throws {
        let row = try decodedMessage(#"""
        {"id":10,"pair_id":12,"sender_id":45,"body":"[content_hidden_blocked]",
         "content_hidden":true,"created_at":"2026-08-13T10:02:00+00:00"}
        """#)

        XCTAssertEqual(
            PairTimelineBlockedText.messageBody(of: row),
            BlockedContentMasking.placeholder
        )
        XCTAssertNotEqual(
            PairTimelineBlockedText.messageBody(of: row),
            BlockedContentMasking.sentinel
        )
    }

    /// A bodyless row renders nothing rather than a redaction notice claiming
    /// words were hidden that were never typed — the exception
    /// `PairTimelineBlockedText.title(of:)` makes for a titleless cash row.
    func testABodylessMessageRendersNothingRatherThanAPlaceholder() throws {
        let row = try decodedMessage(#"""
        {"id":11,"pair_id":12,"sender_id":45,"created_at":"2026-08-13T10:03:00+00:00"}
        """#)

        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertTrue(PairTimelineBlockedText.messageBody(of: row).isEmpty)
    }
}

/// The words half of the same thread: what a REFRESH is allowed to do to pages
/// the reader already has, and what a refusal is allowed to say about them.
@MainActor
final class PairMessagesThreadTests: XCTestCase {

    private func makeModel(
        stub: PairMessagesStub,
        pairId: Int = 12
    ) throws -> (PairMessagesModel, String) {
        let suiteName = "PairMessagesThreadTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let client = APIClient(
            tokenStore: PairThreadTestTokenStore(),
            dataLoader: stub.load
        )
        return (
            PairMessagesModel(
                pairId: pairId,
                apiClient: client,
                idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
            ),
            suiteName
        )
    }

    private static func page(ids: [Int], senderId: Int = 7, hasMore: Bool) -> String {
        let items = ids.map { id in
            #"{"id":\#(id),"pair_id":12,"sender_id":\#(senderId),"body":"m\#(id)","created_at":"2026-08-13T10:0\#(id % 10):00+00:00"}"#
        }.joined(separator: ",")
        return #"{"items":[\#(items)],"has_more":\#(hasMore)}"#
    }

    // MARK: - A refresh must not destroy the pages the reader loaded

    /// `loadInitial(force: true)` runs on `.onAppear`, on foregrounding, on
    /// pull-to-refresh and after every successful cash action. It used to replace
    /// the array with the newest page, so every "Load older" tap was undone by the
    /// next refresh — while the money events those words annotate stayed put,
    /// because the money half already merges (`refreshedHistoryItems(page:preserving:)`).
    func testARefreshKeepsTheOlderPagesTheReaderLoaded() async throws {
        let stub = PairMessagesStub()
        stub.newestPages = [
            Self.page(ids: [10, 11], hasMore: true),
            Self.page(ids: [10, 11, 12], hasMore: true)
        ]
        stub.olderPages[10] = Self.page(ids: [8, 9], hasMore: false)
        let (model, suite) = try makeModel(stub: stub)
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        model.currentUserId = 7

        await model.loadInitial()
        XCTAssertEqual(model.messages.map(\.id), [10, 11])
        XCTAssertTrue(model.hasOlder)

        await model.loadOlder()
        XCTAssertEqual(model.messages.map(\.id), [8, 9, 10, 11])
        XCTAssertFalse(model.hasOlder, "the older page said it was the last one")

        await model.loadInitial(force: true)

        XCTAssertEqual(model.messages.map(\.id), [8, 9, 10, 11, 12])
        XCTAssertFalse(
            model.hasOlder,
            "a preserved tail must not re-offer 'load older' for rows already held"
        )
    }

    /// ...but only where the two ranges TOUCH. Nothing promises they do: more
    /// than a page can land between two refreshes, and keeping the tail then
    /// concatenates `[8, 9] + [20, 21]` across a gap the reader cannot reach —
    /// `loadOlder` pages off the GLOBALLY oldest id, so `before_id` can never
    /// address a hole in the middle, and preserving a tail also freezes
    /// `hasOlder`, which is what left the missing rows silent AND unrecoverable.
    /// A non-overlapping page falls back to taking the fresh page whole.
    func testARefreshThatSkipsPastTheHeldTailReplacesItRatherThanSplicingAHole() async throws {
        let stub = PairMessagesStub()
        stub.newestPages = [
            Self.page(ids: [10, 11], hasMore: true),
            Self.page(ids: [20, 21], hasMore: true)
        ]
        stub.olderPages[10] = Self.page(ids: [8, 9], hasMore: false)
        stub.olderPages[20] = Self.page(ids: [18, 19], hasMore: true)
        let (model, suite) = try makeModel(stub: stub)
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        model.currentUserId = 7

        await model.loadInitial()
        await model.loadOlder()
        XCTAssertEqual(model.messages.map(\.id), [8, 9, 10, 11])
        XCTAssertFalse(model.hasOlder, "the older page said it was the last one")

        // Nine messages the reader never saw landed; the fresh page starts past
        // everything held.
        await model.loadInitial(force: true)

        XCTAssertEqual(model.messages.map(\.id), [20, 21], "no row may be spliced across the gap")
        XCTAssertTrue(model.hasOlder, "the affordance must come back for a page that repages")

        // And the gap is reachable again, which the frozen affordance made impossible.
        await model.loadOlder()
        XCTAssertEqual(model.messages.map(\.id), [18, 19, 20, 21])
    }

    /// The unchanged half: a FIRST load has nothing to preserve, so the newest
    /// page and its cursor are taken exactly as before.
    func testAFirstLoadStillTakesTheNewestPageWhole() async throws {
        let stub = PairMessagesStub()
        stub.newestPages = [Self.page(ids: [10, 11], hasMore: true)]
        let (model, suite) = try makeModel(stub: stub)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await model.loadInitial()

        XCTAssertEqual(model.messages.map(\.id), [10, 11])
        XCTAssertTrue(model.hasOlder)
        XCTAssertTrue(model.hasLoaded)
        XCTAssertFalse(model.isUnavailable)
    }

    // MARK: - Two in-flight bubbles carrying the same words

    /// One landed message retires ONE optimistic bubble. Matching on set
    /// membership retired both, and the second send's later failure then had no
    /// row to mark `.failed` — no error, no Retry, nothing on screen.
    func testOneLandedMessageRetiresOnlyTheOldestTwinBubble() {
        let first = PairMessagesModel.OutgoingMessage(
            id: "a",
            body: "ok",
            createdAt: Date(timeIntervalSince1970: 1),
            state: .sending
        )
        let second = PairMessagesModel.OutgoingMessage(
            id: "b",
            body: "ok",
            createdAt: Date(timeIntervalSince1970: 2),
            state: .sending
        )

        let retained = PairMessagesModel.retainedOutgoing(
            [first, second],
            confirmedBodies: ["ok"]
        )

        XCTAssertEqual(retained.map(\.id), ["b"], "the oldest twin is the one that landed")
    }

    /// Both landing retires both, so the counting rule does not leak a bubble.
    func testBothTwinsLandingRetiresBoth() {
        let bubbles = ["a", "b"].map { id in
            PairMessagesModel.OutgoingMessage(
                id: id,
                body: "ok",
                createdAt: Date(timeIntervalSince1970: 1),
                state: .sending
            )
        }

        XCTAssertTrue(
            PairMessagesModel.retainedOutgoing(bubbles, confirmedBodies: ["ok", "ok"]).isEmpty
        )
    }

    /// A bubble that already failed is not in flight, so no refresh may retire it:
    /// it is the only thing carrying Retry and the typed words.
    func testARefreshNeverRetiresAFailedBubble() {
        let failed = PairMessagesModel.OutgoingMessage(
            id: "a",
            body: "ok",
            createdAt: Date(timeIntervalSince1970: 1),
            state: .failed(message: "nope")
        )

        XCTAssertEqual(
            PairMessagesModel.retainedOutgoing([failed], confirmedBodies: ["ok"]).map(\.id),
            ["a"]
        )
    }

    // MARK: - The content filter's refusal

    /// `NotObjectionable` fails `body` inside a `422 validation_error`
    /// (`SendPairMessageController.php:24`), and the top-level code short-circuits
    /// the resolver into the generic "check the details" — about a composer with
    /// exactly one field. The thread now says the sentence every other composer
    /// already says.
    func testARefusedMessageSaysItWasRefusedRatherThanCheckTheDetails() async throws {
        let stub = PairMessagesStub()
        stub.newestPages = [Self.page(ids: [], hasMore: false)]
        stub.sendStatus = 422
        stub.sendBody = #"""
        {"message":"Validation error.","code":"validation_error",
         "errors":{"body":["moderation.objectionable_content"]}}
        """#
        let (model, suite) = try makeModel(stub: stub)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await model.loadInitial()
        await model.send(body: "ahmoq")

        XCTAssertEqual(model.outgoing.count, 1, "the bubble stays so Retry and Discard stay")
        let state = try XCTUnwrap(model.outgoing.first?.state)
        XCTAssertEqual(state, .failed(message: "moderation_field_refused".localized))
        XCTAssertFalse(model.isBlockedByModeration, "a refused word is not a block")
    }

    /// A block still wins the sentence, because it also disables the composer —
    /// the reason the arm reads after the refusal check.
    func testABlockStillReportsTheBlockedComposerCopy() async throws {
        let stub = PairMessagesStub()
        stub.newestPages = [Self.page(ids: [], hasMore: false)]
        stub.sendStatus = 422
        stub.sendBody = #"""
        {"message":"You cannot create new records with this user.",
         "code":"moderation.user_blocked"}
        """#
        let (model, suite) = try makeModel(stub: stub)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await model.loadInitial()
        await model.send(body: "hello")

        XCTAssertTrue(model.isBlockedByModeration)
        let state = try XCTUnwrap(model.outgoing.first?.state)
        XCTAssertEqual(state, .failed(message: "chat_blocked_composer".localized))
    }
}

/// The money half's own race: a command tapped while a BACKGROUND refresh is
/// running must reach the network.
@MainActor
final class PairCashCommandInFlightTests: XCTestCase {

    /// `fetchPairDetails` raises `isLoading` inside `RealtimeRefreshGate.run`'s
    /// `onStart` and holds it across every queued round trip, so on a slow link it
    /// is up for seconds at a time. Confirm receipt guarded on that same flag and
    /// was refused LOCALLY — reported to the borrower as a failure, with the
    /// signed document already dismissed, for the one command in the system that
    /// creates the obligation.
    func testConfirmCashReceiptIsNotSwallowedByABackgroundRefresh() async throws {
        let suiteName = "PairCashCommandInFlightTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { UserDefaults().removePersistentDomain(forName: suiteName) }

        let stub = PairCashCommandStub()
        let viewModel = PairDetailViewModel(
            pairId: 12,
            apiClient: APIClient(
                tokenStore: PairThreadTestTokenStore(),
                dataLoader: stub.load
            ),
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
        )

        // What a background refresh leaves on screen while it runs.
        viewModel.isLoading = true

        let succeeded = await viewModel.confirmCashReceipt(
            cashHandoverId: 5,
            acceptedDocumentHash: "hash"
        )

        XCTAssertTrue(succeeded, "the command was refused locally before this fix")
        XCTAssertEqual(stub.postPaths, ["/api/cash-handovers/5/confirm-receipt"])
    }
}

/// A scripted `/pairs/{pair}/messages` transport: newest pages are served in
/// order and the last one repeats, older pages are keyed by the `before_id` the
/// client actually sent.
private final class PairMessagesStub {
    private static let emptyPage = #"{"items":[],"has_more":false}"#

    var newestPages: [String] = [PairMessagesStub.emptyPage]
    var olderPages: [Int: String] = [:]
    var sendStatus = 201
    var sendBody = #"{"data":{"id":99,"pair_id":12,"sender_id":7,"body":"m99"}}"#
    private(set) var newestPageLoads = 0

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let url = try XCTUnwrap(request.url)
        let status: Int
        let body: String

        if (request.httpMethod ?? "GET").uppercased() == "POST" {
            status = sendStatus
            body = sendBody
        } else if let beforeId = Self.beforeId(in: url) {
            status = 200
            body = olderPages[beforeId] ?? Self.emptyPage
        } else {
            status = 200
            body = newestPages.isEmpty
                ? Self.emptyPage
                : newestPages[min(newestPageLoads, newestPages.count - 1)]
            newestPageLoads += 1
        }

        let response = try XCTUnwrap(
            HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
        )
        return (Data(body.utf8), response)
    }

    private static func beforeId(in url: URL) -> Int? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "before_id" })?
            .value else {
            return nil
        }
        return Int(value)
    }
}

/// Answers the one cash-loan command and refuses every read, so the command's
/// own post-write refreshes stay quiet (both of them swallow their failures).
private final class PairCashCommandStub {
    private static let commandPayload = #"{"data":{"id":60,"kind":"borrow_request","creator_id":45,"borrower_id":7,"lender_id":45,"title":"Loan","amount":"500000.00","currency_code":"UZS","status":3},"idempotent_replay":false}"#

    private(set) var postPaths: [String] = []

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let url = try XCTUnwrap(request.url)
        let isPost = (request.httpMethod ?? "GET").uppercased() == "POST"
        if isPost {
            postPaths.append(url.path)
        }

        let body = isPost ? Self.commandPayload : #"{"message":"Server error."}"#
        let response = try XCTUnwrap(
            HTTPURLResponse(
                url: url,
                statusCode: isPost ? 200 : 500,
                httpVersion: nil,
                headerFields: nil
            )
        )
        return (Data(body.utf8), response)
    }
}

private final class PairThreadTestTokenStore: SessionTokenStore {
    private let lock = NSLock()
    private var token: String? = "token"

    var isLoggedIn: Bool { getToken() != nil }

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
