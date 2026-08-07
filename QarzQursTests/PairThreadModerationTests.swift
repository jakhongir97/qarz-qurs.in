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
}
