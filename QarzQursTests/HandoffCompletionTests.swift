import XCTest
@testable import Qarz_Qurs

/// The last of the 2026-08-11 handoff: the two flows the previous pass
/// deliberately deferred (§0.0.2b, §0.0.13) and the five contract gaps a
/// section-by-section audit of the client then confirmed.
final class ExpenseReviewContractTests: XCTestCase {

    // MARK: - §0.0.2b — the review call

    /// The review body is *the create body for that scope*, minus `finalize` and
    /// the three review fields. Anything else and the document the creator signs
    /// describes a split the create will not send.
    func testReviewAndCreateBodiesAreBuiltFromTheSameFields() throws {
        let input = try validatedGroupInput()
        let review = try encoded(ExpenseCreationSupport.buildGroupRequest(from: input))

        XCTAssertNil(review["review_token"], "nothing is reviewed yet")
        XCTAssertNil(review["accepted_terms"])
        XCTAssertNil(review["accepted_document_hash"])
        XCTAssertNil(review["finalize"], "the review body carries no finalize flag")
        XCTAssertEqual(review["planned_amount"] as? String, "300000.00")
        XCTAssertEqual(review["split_type"] as? Int, 1)

        let created = try encoded(
            ExpenseCreationSupport.reviewed(
                ExpenseCreationSupport.buildGroupRequest(from: input),
                with: commitment()
            )
        )

        // Every key of the reviewed body is still there, unchanged.
        for (key, _) in review {
            XCTAssertNotNil(created[key], "reviewing must not drop `\(key)` from the create body")
        }
        XCTAssertEqual(created["planned_amount"] as? String, review["planned_amount"] as? String)
    }

    /// The three fields a reviewed create quotes back, plus the evidence trio.
    /// `accepted_terms` is validated with Laravel's `accepted` rule, which a JSON
    /// `true` satisfies.
    func testReviewedCreateCarriesTokenTermsAndHash() throws {
        let object = try encoded(
            ExpenseCreationSupport.reviewed(
                ExpenseCreationSupport.buildGroupRequest(from: try validatedGroupInput()),
                with: commitment()
            )
        )

        XCTAssertEqual(object["review_token"] as? String, "1f8e0f10-0000-4000-8000-000000000001")
        XCTAssertEqual(object["accepted_terms"] as? Bool, true)
        XCTAssertEqual(
            object["accepted_document_hash"] as? String,
            String(repeating: "a", count: 64)
        )
        // Recorded against the signature. These endpoints read the BODY fields,
        // never the headers — unlike the three cash-loan commands (§1.1).
        XCTAssertEqual(object["locale"] as? String, "ru")
        XCTAssertEqual(object["device_id"] as? String, "device-1")
        XCTAssertEqual(object["app_version"] as? String, "1.2.3")
    }

    /// The pair body keys its total `amount` and the group body keys it
    /// `planned_amount`. Reviewing must not quietly normalise one onto the other.
    func testReviewedPairCreateKeepsTheScopeSpecificAmountKey() throws {
        let input = try validatedPairInput()
        let object = try encoded(
            ExpenseCreationSupport.reviewed(
                try ExpenseCreationSupport.buildPairRequest(from: input, pairUsers: []),
                with: commitment()
            )
        )

        XCTAssertEqual(object["amount"] as? String, "60000.00")
        XCTAssertNil(object["planned_amount"], "the PAIR endpoint takes `amount`")
        XCTAssertEqual(object["review_token"] as? String, "1f8e0f10-0000-4000-8000-000000000001")
    }

    /// A nil-token commitment must encode nothing at all: omitting the three
    /// review fields is documented as byte-identical to the pre-§0.0.2b create.
    func testAnUnreviewedCreateIsUnchanged() throws {
        let input = try validatedGroupInput()
        let plain = try encoded(ExpenseCreationSupport.buildGroupRequest(from: input))
        XCTAssertFalse(plain.keys.contains("review_token"))
        XCTAssertFalse(plain.keys.contains("accepted_terms"))
        XCTAssertFalse(plain.keys.contains("accepted_document_hash"))
        XCTAssertFalse(plain.keys.contains("locale"))
    }

    // MARK: - §0.0.2b — the routes

    func testReviewEndpointsSitUnderTheirScope() {
        XCTAssertEqual(APIEndpoints.Path.expenseReview(groupId: 7).string, "/groups/7/expenses/review")
        XCTAssertEqual(APIEndpoints.Path.pairExpenseReview(pairId: 9).string, "/pairs/9/expenses/review")
    }

    // MARK: - §0.0.2b — the document

    /// ⚠️ `title` is the DOCUMENT title; the expense title the user typed is
    /// `summary.title`. The trap is easy to fall into on a screen that shows both.
    func testDocumentTitleIsNotTheExpenseTitle() throws {
        let document = try decodedDocument()

        XCTAssertEqual(document.title, "Xarajatni tasdiqlash")
        XCTAssertEqual(document.summary?.title, "Dinner")
        XCTAssertNotEqual(document.title, document.summary?.title)
        XCTAssertEqual(document.summary?.payerName, "Aziza Karimova")
    }

    /// The split table is why this sheet earns a round trip: create appends
    /// `paid_by_user_id` to the participants when it was not listed, so
    /// "300 000 with two friends" is 100 000 each and not 150 000.
    func testDocumentCarriesTheSplitIncludingThePayer() throws {
        let document = try decodedDocument()

        XCTAssertEqual(document.participants.count, 3)
        XCTAssertEqual(document.participants.map(\.shareAmountMinor), [10_000_000, 10_000_000, 10_000_000])
        XCTAssertEqual(document.participants.filter(\.isPayer).map(\.userId), [1])
        XCTAssertEqual(document.plannedAmountMinor, 30_000_000)
        XCTAssertEqual(document.currencyCode, "UZS")
        XCTAssertEqual(document.splitType, .equal)
        XCTAssertEqual(document.displayLocale, "uz")
        XCTAssertEqual(document.contentHash, String(repeating: "b", count: 64))
    }

    /// `bundle_id` is signed along with the rest, because a bundled expense
    /// settles through the bundle's netted obligations instead of its own — and
    /// the server prose never mentions bundling, so the client owes that line.
    func testBundledDocumentExposesTheBundleId() throws {
        XCTAssertNil(try decodedDocument().bundleId)
        XCTAssertEqual(try decodedDocument(bundleId: 12).bundleId, 12)
    }

    /// The response's own participants are preferred over `normalized_terms`',
    /// because the document's list is inside the hash.
    func testDocumentParticipantsWinOverNormalizedTerms() throws {
        let response = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON().utf8)
        )
        let document = try XCTUnwrap(response.data.acceptanceDocument)
        let terms = try XCTUnwrap(response.data.normalizedTerms)

        XCTAssertEqual(terms.participants.count, 3)
        XCTAssertEqual(document.participantRows(fallback: terms.participants).count, 3)
        XCTAssertEqual(
            document.participantRows(fallback: []).map(\.userId),
            document.participants.map(\.userId)
        )
        XCTAssertEqual(response.data.reviewToken, "1f8e0f10-0000-4000-8000-000000000001")
        XCTAssertNotNil(response.expiresAt)
    }

    /// A review whose document did not arrive is nothing to sign, and posting a
    /// hash of app-rendered copy is the one thing this flow must never do.
    func testAReviewWithoutADocumentIsNotSignable() throws {
        let response = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(#"{"data":{"review_token":"t","review_expires_at":null}}"#.utf8)
        )
        XCTAssertNil(PendingExpenseReview(response: response))
    }

    // MARK: - §0.0.2b — the refusals

    /// Each review-lifecycle code has its own recovery, and two of them are
    /// silent: nothing was written and the terms have not changed.
    func testReviewRefusalsMapToTheirPrescribedRecovery() {
        XCTAssertEqual(ExpenseReviewRecovery.from(errorCode: "expense.review_expired"), .remint)
        XCTAssertEqual(ExpenseReviewRecovery.from(errorCode: "expense.review_already_used"), .remint)
        XCTAssertEqual(ExpenseReviewRecovery.from(errorCode: "expense.review_not_found"), .remint)
        XCTAssertEqual(
            ExpenseReviewRecovery.from(errorCode: "expense_bundle.not_editable"),
            .remintWithoutBundle
        )
        // A hash the server never issued is a client bug, not a user-recoverable
        // state — it must surface rather than loop.
        XCTAssertEqual(
            ExpenseReviewRecovery.from(errorCode: "expense.review_document_hash_mismatch"),
            .surface
        )
        XCTAssertEqual(
            ExpenseReviewRecovery.from(errorCode: "expense.review_integrity_failed"),
            .surface
        )
        XCTAssertEqual(ExpenseReviewRecovery.from(errorCode: "expense.review_rate_limited"), .throttled)
        // Anything else falls through to ordinary error handling.
        XCTAssertNil(ExpenseReviewRecovery.from(errorCode: "moderation.user_blocked"))
        XCTAssertNil(ExpenseReviewRecovery.from(errorCode: nil))
    }

    /// A live token is reused rather than re-minted — the review endpoint is
    /// throttled at 20/minute per user and a second unredeemed review buys
    /// nothing.
    func testAReviewIsLiveUntilItsOwnExpiryPasses() throws {
        let response = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON(expiresAt: "2030-01-01T00:00:00+00:00").utf8)
        )
        let pending = try XCTUnwrap(PendingExpenseReview(response: response))
        XCTAssertFalse(pending.isExpired())

        let expired = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON(expiresAt: "2020-01-01T00:00:00+00:00").utf8)
        )
        XCTAssertTrue(try XCTUnwrap(PendingExpenseReview(response: expired)).isExpired())

        // A missing `review_expires_at` reads as still-live: the server is the
        // authority on the TTL and answers `expense.review_expired` if it
        // disagrees, whereas guessing "expired" strands a perfectly good token.
        let undated = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON(expiresAt: nil).utf8)
        )
        XCTAssertFalse(try XCTUnwrap(PendingExpenseReview(response: undated)).isExpired())
    }

    /// The commitment pins the DOCUMENT's language, not the app's current one:
    /// the two differ when the user switches language after reading, and the
    /// evidence row must name the words that were actually read.
    func testCommitmentPinsTheDocumentsOwnLocale() throws {
        let response = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON(displayLocale: "ru").utf8)
        )
        let pending = try XCTUnwrap(PendingExpenseReview(response: response))

        let commitment = pending.commitment(acceptedDocumentHash: pending.document.contentHash)
        XCTAssertEqual(commitment.locale, "ru")
        XCTAssertEqual(commitment.acceptedDocumentHash, pending.document.contentHash)
        XCTAssertEqual(commitment.reviewToken, pending.token)
    }

    // MARK: - Helpers

    private func validatedGroupInput() throws -> ExpenseCreateInput {
        switch ExpenseCreationSupport.validateInput(
            scope: .group(7),
            title: "Dinner",
            amount: "300000",
            splitType: .equal,
            participants: [1, 2, 3],
            customSharesByUserId: [:],
            bundleId: nil,
            currencyCode: "UZS"
        ) {
        case .success(let input): return input
        case .failure(let error): throw error
        }
    }

    private func validatedPairInput() throws -> ExpenseCreateInput {
        switch ExpenseCreationSupport.validateInput(
            scope: .pair(9),
            title: "Taxi",
            amount: "60000",
            splitType: .equal,
            participants: [44, 45],
            customSharesByUserId: [:],
            bundleId: nil,
            currencyCode: "UZS"
        ) {
        case .success(let input): return input
        case .failure(let error): throw error
        }
    }

    private func commitment() -> ExpenseReviewCommitment {
        ExpenseReviewCommitment(
            reviewToken: "1f8e0f10-0000-4000-8000-000000000001",
            acceptedDocumentHash: String(repeating: "a", count: 64),
            locale: "ru",
            deviceId: "device-1",
            appVersion: "1.2.3"
        )
    }

    private func encoded(_ value: any Encodable) throws -> [String: Any] {
        try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any]
        )
    }

    private func decodedDocument(bundleId: Int? = nil) throws -> ExpenseReviewAcceptanceDocument {
        let response = try JSONDecoder().decode(
            ExpenseReviewResponse.self,
            from: Data(reviewResponseJSON(bundleId: bundleId).utf8)
        )
        return try XCTUnwrap(response.data.acceptanceDocument)
    }

    private func reviewResponseJSON(
        bundleId: Int? = nil,
        displayLocale: String = "uz",
        expiresAt: String? = "2030-01-01T00:00:00+00:00"
    ) -> String {
        let bundle = bundleId.map(String.init) ?? "null"
        let expires = expiresAt.map { "\"\($0)\"" } ?? "null"
        let participants = """
        [{"user_id":1,"full_name":"Aziza Karimova","share_amount":"100000.00","share_amount_minor":10000000,"is_payer":true},
         {"user_id":2,"full_name":"Bobur","share_amount":"100000.00","share_amount_minor":10000000,"is_payer":false},
         {"user_id":3,"full_name":"Bekzod","share_amount":"100000.00","share_amount_minor":10000000,"is_payer":false}]
        """
        return """
        {"data":{
          "review_token":"1f8e0f10-0000-4000-8000-000000000001",
          "review_expires_at":\(expires),
          "normalized_terms":{
            "planned_amount":"300000.00","currency_code":"UZS","split_type":1,
            "paid_by_user_id":1,"due_date":null,"title":"Dinner","note":null,"period":null,
            "participants":\(participants)},
          "acceptance_document":{
            "document_type":"expense_creation_review","version":"2026-08-11",
            "review_token":"1f8e0f10-0000-4000-8000-000000000001",
            "scope_type":1,"scope_id":7,"creator_id":1,"paid_by_user_id":1,
            "planned_amount":"300000.00","planned_amount_minor":30000000,
            "currency_code":"UZS","split_type":1,"due_date":null,"bundle_id":\(bundle),
            "participants":\(participants),
            "summary":{"title":"Dinner","note":null,"period":null,"payer_name":"Aziza Karimova"},
            "display_locale":"\(displayLocale)",
            "title":"Xarajatni tasdiqlash","acceptance_text":"…","checkbox_label":"…","legal_note":"…",
            "content_hash":"\(String(repeating: "b", count: 64))"}}}
        """
    }
}

/// §0.0.13 — the keepable copy of what two people agreed.
final class AgreementContractTests: XCTestCase {

    /// One route, not four: the record is addressed by `source_type` +
    /// `source_id`, the way obligations are addressed everywhere else.
    func testAgreementIsAddressedBySourceTypeAndId() throws {
        let path = APIEndpoints.Path.agreement(sourceType: .debt, sourceId: 27)
        XCTAssertEqual(path.string, "/agreements")

        let url = try XCTUnwrap(path.url)
        let query = try queryItems(of: url)
        XCTAssertEqual(query["source_type"], "1")
        XCTAssertEqual(query["source_id"], "27")
        // Always explicit: the route defaults to `html`, and a client meaning to
        // decode JSON must never let a server-side default choose.
        XCTAssertEqual(query["format"], "json")
        XCTAssertNil(query["participant_user_id"], "a debtor asks for their own copy")
    }

    /// A creditor with more than one debtor must say which agreement they mean,
    /// or the call is `422 agreement.participant_required`.
    func testParticipantAndFormatTravelWhenTheCallerNamesThem() throws {
        let url = try XCTUnwrap(
            APIEndpoints.Path.agreement(
                sourceType: .expense,
                sourceId: 31,
                participantUserId: 45,
                format: .html
            ).url
        )
        let query = try queryItems(of: url)
        XCTAssertEqual(query["source_type"], "2")
        XCTAssertEqual(query["participant_user_id"], "45")
        XCTAssertEqual(query["format"], "html")
    }

    /// **Read `signatures.creditor.method`; do not assume it.** `signed_the_terms`
    /// is a real signature — an expense created through the §0.0.2b review, where
    /// the creditor signed a hashed document before the expense existed — and
    /// rendering it as `finalized_the_record` would understate the evidence.
    func testCreditorMethodDistinguishesAFinalizeFromASignature() throws {
        let finalized = try decodeAgreement(creditorMethod: "finalized_the_record")
        let creditor = try XCTUnwrap(finalized.signatures?.creditor)
        XCTAssertEqual(creditor.method, .finalizedTheRecord)
        XCTAssertFalse(creditor.signedADocument)
        XCTAssertNil(creditor.documentHash)
        XCTAssertNil(creditor.locale)

        let signed = try decodeAgreement(
            creditorMethod: "signed_the_terms",
            creditorDocumentVersion: "2026-08-11",
            creditorDocumentHash: String(repeating: "c", count: 64),
            creditorLocale: "uz"
        )
        let signer = try XCTUnwrap(signed.signatures?.creditor)
        XCTAssertEqual(signer.method, .signedTheTerms)
        XCTAssertTrue(signer.signedADocument)
        XCTAssertEqual(signer.documentVersion, "2026-08-11")
        XCTAssertEqual(signer.locale, "uz")
    }

    func testDebtorSignatureIsAnAcceptedDocument() throws {
        let agreement = try decodeAgreement()
        let debtor = try XCTUnwrap(agreement.signatures?.debtor)
        XCTAssertEqual(debtor.method, .acceptedTheDocument)
        XCTAssertTrue(debtor.signedADocument)
        XCTAssertEqual(debtor.locale, "uz")
        XCTAssertTrue(agreement.signed)
        XCTAssertEqual(agreement.contentHash, String(repeating: "d", count: 64))
    }

    /// The code is real and stable, but `/v/{code}` is **not live yet** and 404s
    /// today — and a revoked link means the paper is stale. Neither may be turned
    /// into something scannable, which is why the model exposes no QR at all and
    /// answers only "may this be printed as text".
    func testVerificationIsWithheldWhenRevoked() throws {
        let live = try XCTUnwrap(try decodeAgreement().verification)
        XCTAssertEqual(live.code, "8FQ2K7M4XV")
        XCTAssertEqual(live.url, "https://qarz-qurs.uz/v/8FQ2K7M4XV")
        XCTAssertFalse(live.revoked)
        XCTAssertTrue(live.isPresentable)

        let revoked = try XCTUnwrap(try decodeAgreement(revoked: true).verification)
        XCTAssertTrue(revoked.revoked)
        XCTAssertFalse(revoked.isPresentable, "a stale copy verifies nothing")
    }

    /// Unsigned records are downloadable too, and say so — they must never be
    /// presented as an agreement.
    func testUnsignedRecordsDecodeAndSaySo() throws {
        let agreement = try decodeAgreement(signed: false)
        XCTAssertFalse(agreement.signed)
    }

    /// `shared.record_status` is one enum, but the two halves of this app still
    /// name its values differently: `2` is `ExpenseStatus.finalized` ("Finalized")
    /// and `DebtStatus.active` ("Active"). The contract calls `2` **ACTIVE**, so
    /// reading a debt through the expense enum told the holder of a live, unpaid
    /// debt that it was "Finalized".
    func testStatusIsNamedInTheRecordsOwnVocabulary() throws {
        let debt = try decodeAgreement(sourceType: 1, recordStatus: 2)
        XCTAssertEqual(debt.statusTitle, DebtStatus.active.title)
        XCTAssertNotEqual(debt.statusTitle, ExpenseStatus.finalized.title)

        let expense = try decodeAgreement(sourceType: 2, recordStatus: 2)
        XCTAssertEqual(expense.statusTitle, ExpenseStatus.finalized.title)

        // No row at all for a status this build does not know (S19.1) — a
        // guessed state on an evidence screen is worse than a missing one.
        XCTAssertNil(try decodeAgreement(sourceType: 1, recordStatus: 99).statusTitle)
    }

    /// Ids and a stable ASCII filename, never the record's title: a user-authored
    /// string has no business in a filename that travels to Files and Mail.
    func testSuggestedFileNameCarriesNoAuthoredText() {
        XCTAssertEqual(
            AgreementRequest(sourceType: .debt, sourceId: 27).suggestedFileName,
            "qarz-qurs-agreement-debt-27.pdf"
        )
        XCTAssertEqual(
            AgreementRequest(sourceType: .expense, sourceId: 31, participantUserId: 45)
                .suggestedFileName,
            "qarz-qurs-agreement-expense-31-45.pdf"
        )
    }

    // MARK: - Helpers

    private func queryItems(of url: URL) throws -> [String: String] {
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        return Dictionary(
            (components.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func decodeAgreement(
        signed: Bool = true,
        revoked: Bool = false,
        sourceType: Int = 1,
        recordStatus: Int = 3,
        creditorMethod: String = "finalized_the_record",
        creditorDocumentVersion: String? = nil,
        creditorDocumentHash: String? = nil,
        creditorLocale: String? = nil
    ) throws -> Agreement {
        func quoted(_ value: String?) -> String { value.map { "\"\($0)\"" } ?? "null" }
        let json = """
        {"data":{
          "source_type":\(sourceType),"source_type_label":"Debt","source_id":27,
          "verification":{"code":"8FQ2K7M4XV","url":"https://qarz-qurs.uz/v/8FQ2K7M4XV","revoked":\(revoked)},
          "creditor_id":11,"debtor_id":12,
          "signed":\(signed),
          "record_status":\(recordStatus),"record_status_label":"Settled",
          "agreed_at":"2026-08-01T10:00:00+00:00","settled_at":"2026-08-05T10:00:00+00:00",
          "content_hash":"\(String(repeating: "d", count: 64))",
          "document":{"content_hash":"\(String(repeating: "d", count: 64))","title":"Qarzni tasdiqlash"},
          "signatures":{
            "creditor":{"user_id":11,"name":"Aziza","agreed_at":"2026-08-01T10:00:00+00:00",
                        "method":"\(creditorMethod)",
                        "document_version":\(quoted(creditorDocumentVersion)),
                        "document_hash":\(quoted(creditorDocumentHash)),
                        "locale":\(quoted(creditorLocale))},
            "debtor":{"user_id":12,"name":"Bobur","agreed_at":"2026-08-02T10:00:00+00:00",
                      "method":"accepted_the_document","document_version":"2026-08-07","locale":"uz"}}}}
        """
        return try JSONDecoder().decode(AgreementResponse.self, from: Data(json.utf8)).data
    }
}

/// The five gaps the section-by-section audit confirmed beyond those two flows.
final class HandoffAuditGapTests: XCTestCase {

    /// §5.7 — the two pay bodies this app could not send.
    ///
    /// `PayOperationInput` took a non-optional `ScopeContext`, so "settle up with
    /// Bekzod" and "pay everything you owe" were unreachable, and settling with
    /// one person across a pair and a group cost two flows.
    func testSettlingWithOnePersonNamesNoScope() {
        let input = PayOperationInput(
            selection: .counterparty(userId: 45),
            amount: nil,
            mode: .all,
            target: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil
        )

        XCTAssertNil(input.filters.scopeType, "naming a scope would narrow a cross-scope settle")
        XCTAssertNil(input.filters.scopeId)
        XCTAssertEqual(input.filters.counterpartyUserId, 45)
        XCTAssertNil(input.filters.sourceType)
        XCTAssertNil(input.scope)
        // Already scopeless, so there is no scope to drop on a membership refusal.
        XCTAssertNil(input.droppingScope)
    }

    func testPayingEverythingSendsNoFilterAtAll() {
        let input = PayOperationInput(
            selection: .everything,
            amount: nil,
            mode: .all,
            target: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil
        )

        XCTAssertNil(input.filters.scopeType)
        XCTAssertNil(input.filters.scopeId)
        XCTAssertNil(input.filters.counterpartyUserId)
        XCTAssertNil(input.filters.sourceType)
        XCTAssertNil(input.filters.sourceId)
        XCTAssertFalse(input.filters.hasNonScopeFilter)
        XCTAssertNil(input.droppingScope)
    }

    /// §5.1 — Home's five calls include `GET /me/cash-payment-requests`, and the
    /// badge behind it has to be *fetched* rather than projected from what this
    /// session happened to send. The adopted set is seeded by `POST /pay`
    /// responses, i.e. by requests the user made as PAYER; a receiver has never
    /// sent one, so a locally-derived count is 0 on a fresh install no matter how
    /// much cash is waiting on them — and only the receiver confirming writes the
    /// ledger (§10.4).
    func testTheCashInboxIsAPaginatedRouteHomeCanCount() throws {
        let url = try XCTUnwrap(APIEndpoints.Path.meCashPaymentRequests(page: 1, perPage: 100).url)
        XCTAssertTrue(url.path.hasSuffix("/me/cash-payment-requests"))

        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let query = Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") }
        )
        XCTAssertEqual(query["page"], "1")
        XCTAssertEqual(query["per_page"], "100", "the route's own cap; asking for more is refused")

        // The rows the badge counts are the PENDING ones where the reader is the
        // receiver — a payer's own outgoing request is not an action item for
        // them, and a resolved one is nobody's.
        let payload = try JSONDecoder().decode(
            FlexibleListPayload<CashPaymentRequest>.self,
            from: Data(
                #"""
                {"data":[
                  {"id":16,"payer_id":51,"receiver_id":50,"amount":"50000.00",
                   "currency_code":"UZS","status":1},
                  {"id":17,"payer_id":50,"receiver_id":51,"amount":"20000.00",
                   "currency_code":"UZS","status":1},
                  {"id":18,"payer_id":51,"receiver_id":50,"amount":"30000.00",
                   "currency_code":"UZS","status":2}],
                 "pagination":{"current_page":1,"per_page":100,"last_page":1,
                   "total":3,"has_more_pages":false}}
                """#.utf8
            )
        )
        XCTAssertEqual(payload.items.count, 3)
        let awaitingMe = payload.items.filter { $0.receiverId == 50 && $0.status == .pending }
        XCTAssertEqual(awaitingMe.map(\.id), [16], "not the outgoing one, not the confirmed one")
    }

    /// §0.0.10 / §5.2 — the five filters carry the same names on `/me/balances`
    /// and on `/pay` so the query that produced the figure is the body that pays
    /// it. That only holds if the query actually SENDS them: `/me/balances` stops
    /// at 200 rows with no second page, so narrowing on arrival instead of on the
    /// wire filters a list the server may already have truncated, and the
    /// settle-up picker would show fewer debts than the payment settles.
    func testBalancesNarrowsWithTheSameFiltersThePaymentUses() throws {
        func query(_ path: APIEndpoints.Path) throws -> [String: String] {
            let url = try XCTUnwrap(path.url)
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            return Dictionary(
                uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") }
            )
        }

        let person = try query(.meBalances(type: .pay, counterpartyUserId: 45))
        XCTAssertEqual(person["counterparty_user_id"], "45")
        XCTAssertNil(person["scope_type"], "a cross-scope settle must not name a scope")
        XCTAssertNil(person["scope_id"])

        let scoped = try query(.meBalances(type: .pay, scopeType: .pair, scopeId: 9))
        XCTAssertEqual(scoped["scope_type"], "2", "the integer, matching ScopeTypeEnum and /pay")
        XCTAssertEqual(scoped["scope_id"], "9")

        // Both or neither, exactly as `/pay` requires — half a pair is a 422
        // there, so a query that narrowed on half of one could never be paid.
        let halfPair = try query(.meBalances(type: .pay, scopeType: .pair))
        XCTAssertNil(halfPair["scope_type"])
        XCTAssertNil(halfPair["scope_id"])

        // "Pay everything you owe" narrows nothing but the row cap.
        let everything = try query(.meBalances(type: .pay))
        XCTAssertEqual(everything["type"], "pay")
        XCTAssertEqual(everything["limit"], "\(APIEndpoints.meBalancesMaxLimit)")
        XCTAssertEqual(everything.count, 2)
    }

    /// The scoped form is unchanged — every existing pay entry point still means
    /// "inside this pair or group", and the membership fallback still applies to
    /// it and only to it.
    func testTheScopedFormIsUnchangedAndStillDropsItsScope() {
        let input = PayOperationInput(
            scope: .group(7),
            amount: 5_000,
            mode: .target,
            target: PayTarget(sourceType: .debt, sourceId: 27),
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "UZS"
        )

        XCTAssertEqual(input.filters.scopeType, .group)
        XCTAssertEqual(input.filters.scopeId, 7)
        XCTAssertEqual(input.scope, .group(7))
        let unscoped = input.droppingScope
        XCTAssertNotNil(unscoped, "a scoped call re-asks without its scope on a membership refusal")
        XCTAssertNil(unscoped?.filters.scopeId)
        XCTAssertEqual(unscoped?.filters.sourceId, 27)
    }

    /// §15.2 — `borrow_requests.status` defines no `3` and no `5`. The pair
    /// timeline's open set used to be `[1, 3, 4, 5]`, which invented two codes
    /// and omitted the three where money is most visibly outstanding: **6 FUNDED
    /// is a live loan**, and 9 / 10 are explicitly still unresolved (§11.7).
    func testTheOpenBorrowRequestStatusesAreTheOnesTheEnumDefines() {
        let open: Set<Int> = [1, 4, 6, 9, 10]
        let terminal = PairBorrowRequestStatusRules.terminalStatuses

        XCTAssertEqual(terminal, [2, 7, 8, 11])
        XCTAssertTrue(open.isDisjoint(with: terminal), "a status cannot be both")
        XCTAssertEqual(open.union(terminal), [1, 2, 4, 6, 7, 8, 9, 10, 11])
        XCTAssertFalse(open.contains(3), "borrow_requests.status defines no 3")
        XCTAssertFalse(open.contains(5), "…and no 5")
        for status in [6, 9, 10] {
            XCTAssertFalse(
                PairBorrowRequestStatusRules.isTerminal(status),
                "status \(status) still has money outstanding"
            )
        }

        // The rule is stated once and read by both the timeline branch and the
        // entity-list fallback, so the set above is the shipped one rather than
        // a copy of it.
        XCTAssertEqual(PairBorrowRequestStatusRules.openStatuses, open)
        // Positive, not `!isTerminal`: a status this build has never seen
        // belongs to neither set, and counting it as an unpaid obligation would
        // put a figure on the hero that nothing on the screen can explain.
        XCTAssertFalse(PairBorrowRequestStatusRules.isOpen(3))
        XCTAssertFalse(PairBorrowRequestStatusRules.isOpen(99))
    }

    /// The pair hero counts open items two ways — off `/pairs/{id}/history`
    /// when it has answered, off the entity lists when it has not — and the two
    /// have to report the same number. The fallback ignored borrow requests, so
    /// a funded cash loan simply vanished from the count the moment the history
    /// call failed.
    func testTheFallbackOpenCountIncludesLiveCashLoans() throws {
        func request(status: Int) throws -> BorrowRequest {
            try JSONDecoder().decode(
                BorrowRequest.self,
                from: Data(
                    """
                    {"id":\(status),"pair_id":9,"creator_id":44,"lender_id":45,
                     "amount":"500000.00","currency_code":"UZS","status":\(status)}
                    """.utf8
                )
            )
        }

        let requests = try [1, 4, 6, 9, 10, 2, 7, 8, 11].map(request(status:))
        XCTAssertEqual(
            MoneyChatContextMetricsSupport.openBorrowRequestCount(requests),
            5,
            "the five open states count; the four terminal ones do not"
        )
        XCTAssertEqual(
            MoneyChatContextMetricsSupport.openItemCount(
                openExpenses: 1,
                openDebts: 2,
                openBorrowRequests: MoneyChatContextMetricsSupport.openBorrowRequestCount(requests)
            ),
            8
        )
        // The parameter defaults to zero, so no existing caller changed meaning.
        XCTAssertEqual(
            MoneyChatContextMetricsSupport.openItemCount(openExpenses: 1, openDebts: 2),
            3
        )
    }

    /// §2.5 — `auth.user_inactive` is terminal. It used to fall through to the
    /// generic "try again", so completion 403'd on a blocked account and each
    /// retry spent another face scan on a status no scan can change.
    func testInactiveAccountIsTerminalOnMyIDCompletion() {
        XCTAssertEqual(AuthServerErrorCode(rawValue: "auth.user_inactive"), .userInactive)
        XCTAssertEqual(MyIDTerminalFailure(code: .userInactive), .accountRestricted)
        // Still nil for the codes that are genuinely retryable, so the change
        // did not widen the terminal set.
        XCTAssertNil(MyIDTerminalFailure(code: .codeAlreadyUsed))
        XCTAssertNil(MyIDTerminalFailure(code: .rateLimited))
    }

    /// §13.7 — `context` describes where the report was raised. The money-chat
    /// bubbles and summary sheet are shared between the two threads, so a
    /// group-raised report used to reach the moderator tagged `pair`. No 4xx says
    /// so, because `pair` is a legal value.
    func testReportContextFollowsTheThreadsScope() {
        XCTAssertEqual(ScopeContext.group(7).reportContext, .group)
        XCTAssertEqual(ScopeContext.pair(9).reportContext, .pair)
        XCTAssertEqual(
            ReportContentTarget(
                moneyChatItemID: "expense-18",
                context: ScopeContext.group(7).reportContext
            )?.context,
            .group
        )
    }

    /// §0.0.6 — forgiving is offered on both sides now. It used to exist only on
    /// debts, so an expense whose participant never paid could be neither closed
    /// (close needs SETTLED) nor deleted (an obligation exists).
    func testForgiveIsAddressedByObligationIdAlone() {
        XCTAssertEqual(
            APIEndpoints.Path.forgiveObligation(obligationId: 40).string,
            "/obligations/40/forgive"
        )
    }
}

/// The §0.0.2b round trip, driven end to end through a stubbed transport.
///
/// These are the invariants no shape test can reach: which requests actually go
/// out, in what order, and — the one that matters — that the body which is
/// created is the body that was reviewed.
@MainActor
final class ExpenseReviewFlowTests: XCTestCase {

    func testTheCreateRepeatsTheReviewedBodyAndQuotesItsToken() async {
        let stub = ExpenseReviewStub()
        let viewModel = makeViewModel(stub: stub)
        let flow = ExpenseReviewFlow()

        let start = await flow.presentTerms(viewModel: viewModel, fields: fields())
        XCTAssertEqual(start, .presentedTerms)
        XCTAssertNotNil(flow.pending)
        XCTAssertEqual(flow.reviewedFields, fields())
        XCTAssertNil(viewModel.errorMessage)

        let created = await flow.commit(
            viewModel: viewModel,
            acceptedDocumentHash: ExpenseReviewStub.documentHash
        )

        XCTAssertTrue(created)
        XCTAssertNil(flow.pending, "a redeemed token is spent")
        XCTAssertNil(flow.reviewedFields)
        XCTAssertFalse(flow.isPresentingTerms)

        let calls = await stub.calls
        XCTAssertEqual(
            calls.map(\.path),
            ["/groups/7/expenses/review", "/groups/7/expenses"],
            "review first, then create — never a create the terms were not shown for"
        )

        // The create quotes the token back and repeats the reviewed terms.
        let create = await stub.body(at: 1)
        XCTAssertEqual(create?["review_token"] as? String, ExpenseReviewStub.token)
        XCTAssertEqual(create?["accepted_terms"] as? Bool, true)
        XCTAssertEqual(create?["accepted_document_hash"] as? String, ExpenseReviewStub.documentHash)

        // …and every term it was reviewed under is byte-identical. Compared
        // through re-serialization rather than `String(describing:)`, which
        // prints an address for a bridged NSArray and so "differs" for two
        // identical participant lists.
        let review = await stub.body(at: 0)
        func canonical(_ object: [String: Any]?, _ key: String) -> String {
            guard let value = object?[key] else { return "<absent>" }
            if let data = try? JSONSerialization.data(
                withJSONObject: [key: value],
                options: [.sortedKeys]
            ) {
                return String(decoding: data, as: UTF8.self)
            }
            return String(describing: value)
        }
        for key in ["planned_amount", "currency_code", "split_type", "title", "participants"] {
            XCTAssertEqual(
                canonical(create, key),
                canonical(review, key),
                "`\(key)` differs between the reviewed body and the created one"
            )
            XCTAssertNotEqual(canonical(review, key), "<absent>", "`\(key)` was never reviewed")
        }
    }

    /// A dead token is re-minted silently: nothing was written, the terms have
    /// not changed, and the user has nothing to fix.
    func testAnExpiredTokenIsReMintedWithoutReportingAFailure() async {
        let stub = ExpenseReviewStub(createFailure: (409, "expense.review_expired"))
        let viewModel = makeViewModel(stub: stub)
        let flow = ExpenseReviewFlow()

        _ = await flow.presentTerms(viewModel: viewModel, fields: fields())
        let created = await flow.commit(
            viewModel: viewModel,
            acceptedDocumentHash: ExpenseReviewStub.documentHash
        )

        XCTAssertFalse(created)
        XCTAssertTrue(flow.reminted)
        XCTAssertTrue(flow.isPresentingTerms, "fresh terms are on screen, not an error")
        XCTAssertNotNil(flow.pending)
        XCTAssertNil(viewModel.errorMessage, "a silent recovery must not leave a banner up")

        let calls = await stub.calls
        XCTAssertEqual(
            calls.map(\.path),
            ["/groups/7/expenses/review", "/groups/7/expenses", "/groups/7/expenses/review"],
            "the retry re-reviews; it never re-posts the create with the dead token"
        )
    }

    /// A hash the server never issued is a client bug, not a user-recoverable
    /// state — it must surface rather than loop.
    func testAHashMismatchSurfacesInsteadOfLooping() async {
        let stub = ExpenseReviewStub(createFailure: (409, "expense.review_document_hash_mismatch"))
        let viewModel = makeViewModel(stub: stub)
        let flow = ExpenseReviewFlow()

        _ = await flow.presentTerms(viewModel: viewModel, fields: fields())
        let created = await flow.commit(
            viewModel: viewModel,
            acceptedDocumentHash: ExpenseReviewStub.documentHash
        )

        XCTAssertFalse(created)
        XCTAssertFalse(flow.reminted)
        XCTAssertNotNil(viewModel.errorMessage)
        // The sheet has to come DOWN. `errorMessage` is rendered by the create
        // form underneath it, so a refusal that left the terms up would hide the
        // only explanation the user was ever going to get — and the two create
        // screens read `reminted` to tell a silent re-mint from a real failure,
        // which is only honest if a failure really does dismiss.
        XCTAssertFalse(flow.isPresentingTerms)
        let calls = await stub.calls
        XCTAssertEqual(calls.count, 2, "no re-mint")
    }

    /// A 404 from the review route must NOT create the expense unsigned.
    ///
    /// This test used to assert the opposite, and the fallback it pinned was
    /// reasonable while `/expenses/review` did not exist. It does now — probed
    /// on both dev and prod on 2026-08-13 — so a 404 here is a real fault, and
    /// the old behaviour would silently downgrade a signed create into an
    /// unsigned one: the single outcome a button labelled "review the terms"
    /// must never produce. Nothing is written, and the form says why.
    func testAMissingRouteRefusesRatherThanCreatingUnsigned() async {
        let stub = ExpenseReviewStub(reviewFailure: (404, nil))
        let viewModel = makeViewModel(stub: stub)
        let flow = ExpenseReviewFlow()

        let start = await flow.presentTerms(viewModel: viewModel, fields: fields())

        XCTAssertEqual(start, .failed)
        XCTAssertNil(flow.pending)
        XCTAssertNotNil(viewModel.errorMessage, "a refusal the user cannot see is a silent unsigned create")

        let calls = await stub.calls
        XCTAssertEqual(
            calls.map(\.path),
            ["/groups/7/expenses/review"],
            "the create must not be attempted once the review failed"
        )
    }

    /// …but a 404 that names a review-lifecycle code is a LIVE route answering
    /// about a token. Treating that as "not deployed" would post an unreviewed
    /// create right after the user was shown terms.
    func testATokenLevel404DoesNotLookLikeAMissingRoute() async {
        let stub = ExpenseReviewStub(reviewFailure: (404, "expense.review_not_found"))
        let viewModel = makeViewModel(stub: stub)
        let flow = ExpenseReviewFlow()

        let start = await flow.presentTerms(viewModel: viewModel, fields: fields())

        XCTAssertEqual(start, .failed)
        let calls = await stub.calls
        XCTAssertEqual(calls.map(\.path), ["/groups/7/expenses/review"], "no create went out")
    }

    // MARK: - Helpers

    private func makeViewModel(stub: ExpenseReviewStub) -> ExpensesViewModel {
        ExpensesViewModel(
            scope: .group(7),
            apiClient: APIClient(
                tokenStore: ExpenseReviewTokenStore(),
                dataLoader: stub.load
            )
        )
    }

    private func fields() -> ExpenseSubmissionFields {
        ExpenseSubmissionFields(
            title: "Dinner",
            amount: "300000",
            splitType: .equal,
            participants: [1, 2, 3],
            customSharesByUserId: [:],
            currencyCode: "UZS",
            period: "",
            dueDate: "",
            note: "",
            paidByUserId: 1
        )
    }
}

private final class ExpenseReviewTokenStore: SessionTokenStore {
    var isLoggedIn: Bool { true }
    func saveToken(_ token: String) -> Bool { true }
    func getToken() -> String? { "token" }
    func clearToken() {}
}

private actor ExpenseReviewStub {
    struct Call: Equatable {
        let method: String
        let path: String
    }

    static let token = "1f8e0f10-0000-4000-8000-0000000000ff"
    static let documentHash = String(repeating: "e", count: 64)

    private(set) var calls: [Call] = []
    private var bodies: [[String: Any]] = []
    /// `(status, code)` for the FIRST review call, so a route-level 404 and a
    /// token-level one can be told apart.
    private let reviewFailure: (Int, String?)?
    /// `(status, code)` for the create call.
    private let createFailure: (Int, String?)?

    init(reviewFailure: (Int, String?)? = nil, createFailure: (Int, String?)? = nil) {
        self.reviewFailure = reviewFailure
        self.createFailure = createFailure
    }

    func body(at index: Int) -> [String: Any]? {
        guard bodies.indices.contains(index) else { return nil }
        return bodies[index]
    }

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let path = url.path.replacingOccurrences(of: "/api", with: "")
        let method = request.httpMethod ?? "GET"
        let isFirstReview = path.hasSuffix("/review") && !calls.contains { $0.path == path }

        calls.append(Call(method: method, path: path))
        bodies.append(
            request.httpBody
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
                ?? [:]
        )

        if path.hasSuffix("/review") {
            if isFirstReview, let reviewFailure {
                return (Self.errorBody(code: reviewFailure.1), Self.response(url: url, status: reviewFailure.0))
            }
            return (Self.reviewBody, Self.response(url: url, status: 201))
        }

        if let createFailure, calls.filter({ $0.path == path }).count == 1 {
            return (Self.errorBody(code: createFailure.1), Self.response(url: url, status: createFailure.0))
        }
        return (Self.createdBody, Self.response(url: url, status: 201))
    }

    private static func response(url: URL, status: Int) -> URLResponse {
        HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
    }

    private static func errorBody(code: String?) -> Data {
        let codeJSON = code.map { "\"\($0)\"" } ?? "null"
        return Data(#"{"message":"nope","code":\#(codeJSON)}"#.utf8)
    }

    private static var reviewBody: Data {
        Data("""
        {"data":{
          "review_token":"\(token)",
          "review_expires_at":"2030-01-01T00:00:00+00:00",
          "normalized_terms":{"planned_amount":"300000.00","currency_code":"UZS","split_type":1,
            "paid_by_user_id":1,"title":"Dinner",
            "participants":[{"user_id":1,"full_name":"A","share_amount":"100000.00","is_payer":true}]},
          "acceptance_document":{"document_type":"expense_creation_review","content_hash":"\(documentHash)",
            "planned_amount":"300000.00","currency_code":"UZS","split_type":1,"display_locale":"uz",
            "title":"Xarajatni tasdiqlash","acceptance_text":"x","checkbox_label":"y","legal_note":"z",
            "summary":{"title":"Dinner","payer_name":"A"},
            "participants":[{"user_id":1,"full_name":"A","share_amount":"100000.00","is_payer":true}]}}}
        """.utf8)
    }

    private static var createdBody: Data {
        Data(#"{"data":{"id":91,"scope_id":7,"creator_id":1,"title":"Dinner","currency_code":"UZS","status":1,"split_type":1,"planned_amount":"300000.00","total_paid":"0.00"}}"#.utf8)
    }
}

/// §0.0.21 witnesses. These matter more than their size suggests: the array is
/// inside the HASHED acceptance content, so a debt with witnesses hashes
/// differently from the same debt without, and nothing after the signature can
/// add them. Until this build the whole encode path existed but no view mounted
/// it, so the feature was unreachable — these pin the path end to end.
final class DebtWitnessContractTests: XCTestCase {
    func testWitnessesReachTheCreateBodyAndRespectTheirLimits() throws {
        let normalized = DebtCreationSupport.normalizedWitnesses([
            DebtWitness(name: "  Rustam Aliyev  ", phone: "+998901234567"),
            DebtWitness(name: "Dilnoza Karimova", phone: nil),
            // A third is dropped: the server takes at most two.
            DebtWitness(name: "Third Person", phone: nil),
            // Nameless rows are dropped rather than sent — `name` is required.
            DebtWitness(name: "   ", phone: "+998900000000")
        ])

        XCTAssertEqual(normalized.count, 2, "max 2 witnesses")
        XCTAssertEqual(normalized.first?.name, "Rustam Aliyev", "name is trimmed")
        XCTAssertEqual(normalized.first?.phone, "+998901234567")
        XCTAssertNil(normalized.last?.phone, "phone is optional")
    }

    /// An empty array must not put a `witnesses` key on the wire at all: an
    /// empty list and an absent one hash differently, and every debt created
    /// before this build was signed without the key.
    func testNoWitnessesMeansNoKeyOnTheWire() throws {
        let none = DebtCreationSupport.normalizedWitnesses([])
        XCTAssertTrue(none.isEmpty)

        let draft = CreateGroupDebtDraft()
        XCTAssertTrue(
            DebtWitnessDrafting.wireValues(from: draft.witnesses).isEmpty,
            "a form nobody typed a witness into sends none"
        )
    }

    /// The one combination the server's required `name` cannot accept, and the
    /// one the form must not silently drop.
    func testAPhoneWithNoNameIsReportedRatherThanDropped() {
        var draft = CreateGroupDebtDraft()
        draft.witnesses = [DebtWitnessDraft(name: "", phone: "+998901234567")]
        XCTAssertNotNil(
            draft.witnessValidationMessage,
            "a phone with no name must be refused visibly, not normalized away"
        )
    }
}
