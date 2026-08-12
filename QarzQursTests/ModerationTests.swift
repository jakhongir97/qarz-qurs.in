import XCTest
@testable import Qarz_Qurs

// MARK: - The content filter must not reject ordinary Uzbek

/// The client filter is a port of `app/Domain/Moderation/Actions/ScreenTextAction.php`
/// (wepay dev@892c3bc), and every case below is one the server's own audit found
/// and fixed. They are asserted here because the failure mode is silent and
/// asymmetric: a missed slur is caught by the report queue, whereas a rejected
/// note is a user who cannot record real money (handoff §13.8.2).
final class ObjectionableTextScreeningTests: XCTestCase {

    /// The headline false positive. `kishi` ("person") is the unit an Uzbek bill
    /// is split by and `-si` is a productive possessive, so "taxi, per person"
    /// spells an obscenity ACROSS THE GAP once the spaces are removed. Any
    /// implementation that searches the space-stripped string rejects the single
    /// commonest phrase in an Uzbek expense app.
    func testOrdinaryUzbekPhrasesAreNotRejected() {
        let clean = [
            "Taksi kishi boshiga",
            "kishi boshiga 20000",
            "Dinner, 4 kishi",
            "50000 so'm qarz",
            // `o'lasan` ("you will die") had to be dropped from the wordlist: the
            // apostrophe is invisible to the matcher, so the entry could only
            // ever have matched `olasan` — "you take / you collect", about the
            // most common verb form there is in a debt app.
            "olasan",
            "Pulni olasan",
            // "I will get a haircut" — the same letters as the threat, which is
            // why the threat is matched as a phrase with its object attached.
            "soch oldiraman",
            // `padar` ("father") and `harom` ("illicit") are ordinary words; only
            // the insults built from them are listed.
            "padarim uchun pul",
            "harom emas",
        ]

        for text in clean {
            XCTAssertNil(
                ObjectionableTextScreening.firstMatch(in: text),
                "\(text) is ordinary Uzbek and must not be flagged"
            )
        }
    }

    /// The substitution map rewrites digits to letters so `s3x` is caught, which
    /// means a bare amount folds to a Russian obscenity: `3847` → `ebat`. This
    /// app is made of amounts, so purely numeric tokens never reach the wordlist.
    func testAmountsAreNeverScreened() {
        for amount in ["3847", "50000", "1000000", "3847 so'm", "Qarz 3847"] {
            XCTAssertNil(
                ObjectionableTextScreening.firstMatch(in: amount),
                "\(amount) is an amount and must never be screened"
            )
        }
    }

    /// The Scunthorpe class. Whole-token matching is what makes it impossible:
    /// `assess` does not equal `ass`, and an unanchored search would also turn
    /// `therapist` into a hit.
    func testEnglishWordsContainingListedTermsSurvive() {
        for text in ["therapist", "assess", "Scunthorpe", "coffee", "blades", "grape here"] {
            XCTAssertNil(
                ObjectionableTextScreening.firstMatch(in: text),
                "\(text) must not be flagged"
            )
        }
    }

    func testObviousProfanityIsFlagged() {
        for text in ["fuck", "сука", "SUKA", "Qanjiq", "killyourself"] {
            XCTAssertNotNil(
                ObjectionableTextScreening.firstMatch(in: text),
                "\(text) must be flagged"
            )
        }
    }

    /// Evasion the normaliser is specifically built to survive: leet
    /// substitution, repeated letters, and separators between the characters.
    func testEvasionsAreNormalisedBeforeMatching() {
        for text in ["s3x", "fuuck", "sssuuukkkaaa", "f u c k", "f.u.c.k"] {
            XCTAssertNotNil(
                ObjectionableTextScreening.firstMatch(in: text),
                "\(text) is an evasion of a listed term and must be flagged"
            )
        }
    }

    /// Russian and Uzbek are agglutinative, so stems match as a TOKEN PREFIX.
    /// The prefix anchor is the safety property — `siktirgan` starts with
    /// `siktir`, while `Taksi kishi` merely contains those letters across a gap.
    func testAgglutinatedFormsMatchTheirStem() {
        for text in ["siktirgan", "ебанутый", "ёбаный"] {
            XCTAssertNotNil(
                ObjectionableTextScreening.firstMatch(in: text),
                "\(text) must match its stem"
            )
        }
    }

    /// Threats whose Latin spelling collides with an ordinary verb are carried as
    /// phrases, so the object pronoun is what disambiguates them. Both halves of
    /// this pair must hold or the entry is worthless.
    func testThreatPhrasesNeedTheirObject() {
        XCTAssertNotNil(ObjectionableTextScreening.firstMatch(in: "seni o'ldiraman"))
        XCTAssertNil(ObjectionableTextScreening.firstMatch(in: "soch oldiraman"))
    }

    /// The turned comma is folded away, so the two spellings of the same Uzbek
    /// word must screen identically. If they diverge, the wordlist has an entry
    /// that only matches one keyboard.
    func testUzbekTurnedCommaVariantsFoldTogether() {
        let variants = ["ko'toq", "koʻtoq", "ko`toq", "kotoq"]
        let verdicts = Set(variants.map { ObjectionableTextScreening.firstMatch(in: $0) != nil })
        XCTAssertEqual(verdicts.count, 1, "apostrophe variants must fold to one verdict")
    }

    func testEmptyAndWhitespaceTextIsClean() {
        for text in ["", "   ", "\n\t"] {
            XCTAssertNil(ObjectionableTextScreening.firstMatch(in: text))
        }
    }
}

// MARK: - A block hides words, never money

final class BlockedContentMaskingTests: XCTestCase {

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    /// Contract rule 13: the wire sentinel must never reach a label. It exists so
    /// a client too old to know `content_hidden` still renders something neutral
    /// instead of the slur — it is a machine string, not copy.
    func testTheServerSentinelIsNeverRenderedVerbatim() {
        BlockedContentMasking.Registry.replace(with: [])

        let masked = BlockedContentMasking.maskAuthored(
            BlockedContentMasking.sentinel,
            authorId: 99
        )

        XCTAssertNotEqual(masked, BlockedContentMasking.sentinel)
        XCTAssertEqual(masked, BlockedContentMasking.placeholder)
    }

    /// `GET /me/balances` masks by substituting the sentinel and does NOT stamp
    /// `content_hidden` (`ListCurrentUserBalanceItemsAction.php:207-218`), so
    /// sentinel detection is load-bearing on its own, not a fallback.
    func testSentinelAloneMasksWithoutTheFlagOrABlockedId() {
        BlockedContentMasking.Registry.replace(with: [])

        XCTAssertEqual(
            BlockedContentMasking.maskAuthored(BlockedContentMasking.sentinel, authorId: nil),
            BlockedContentMasking.placeholder
        )
    }

    /// The local blocked-id set is what covers the four surfaces the server does
    /// not mask (handoff §13.8.1), the worst of which leaks the blocked user's
    /// name with no flag at all.
    func testLocalBlockedSetMasksTextTheServerLeftUnmasked() {
        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(
            BlockedContentMasking.maskAuthored("Rent top-up", authorId: 45),
            BlockedContentMasking.placeholder
        )
        XCTAssertEqual(
            BlockedContentMasking.maskAuthored("Rent top-up", authorId: 44),
            "Rent top-up"
        )
    }

    /// A name masks to its own placeholder rather than the text one, so a row
    /// still reads as a person instead of as a redacted note.
    func testNamesMaskToThePersonPlaceholder() {
        BlockedContentMasking.Registry.replace(with: [45])

        XCTAssertEqual(
            BlockedContentMasking.maskAuthoredName("Aziza Karimova", authorId: 45),
            BlockedContentMasking.blockedPersonPlaceholder
        )
        XCTAssertNotEqual(
            BlockedContentMasking.blockedPersonPlaceholder,
            BlockedContentMasking.placeholder
        )
    }

    /// An absent note is not hidden content. Turning nil into the placeholder
    /// would put "Content from a blocked user" under every record that simply
    /// has no note.
    func testNilStaysNil() {
        BlockedContentMasking.Registry.replace(with: [45])
        XCTAssertNil(BlockedContentMasking.maskAuthored(nil, authorId: 45))
        XCTAssertNil(BlockedContentMasking.maskAuthoredName(nil, authorId: 45))
    }

    /// The registry is read from `Decodable` initialisers, which run off the main
    /// actor. This asserts the mirror is actually writable and readable from a
    /// background context — if it ever becomes main-actor-isolated, masking
    /// silently stops happening at decode time.
    func testRegistryIsReadableOffTheMainActor() async {
        BlockedContentMasking.Registry.replace(with: [7])

        let seen = await Task.detached { BlockedContentMasking.Registry.contains(7) }.value
        XCTAssertTrue(seen)
    }
}

// MARK: - The store and the registry must never disagree

/// `ModerationStore` publishes `blockedUserIds` for the UI, but every mask reads
/// `BlockedContentMasking.Registry`. Only `applyBlockedIds` writes both, so any
/// method that assigns `blockedUserIds` directly leaves masking reading a set
/// that is not the one the app believes it has — a failure with no visible
/// symptom until a blocked user's words appear on screen.
@MainActor
final class ModerationStoreRegistryMirrorTests: XCTestCase {

    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "ModerationStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    /// The bug this exists for: `activate` restored the persisted set into
    /// `blockedUserIds` with a direct assignment, so the registry stayed empty
    /// for the whole of launch. The persisted set was read, published, and
    /// consulted by nothing — and the first frame after a relaunch rendered
    /// exactly the text the user had blocked.
    func testActivateMirrorsThePersistedSetIntoTheRegistry() {
        defaults.set([45, 51], forKey: "moderation_blocked_user_ids_v1_44")
        BlockedContentMasking.Registry.replace(with: [])

        let store = ModerationStore(defaults: defaults)
        store.activate(userId: 44)

        XCTAssertEqual(store.blockedUserIds, [45, 51])
        XCTAssertTrue(BlockedContentMasking.Registry.contains(45))
        XCTAssertTrue(BlockedContentMasking.Registry.contains(51))
    }

    /// The registry is process-wide, so a set left behind at sign-out would have
    /// the NEXT account masking against the previous account's blocked ids.
    func testResetClearsTheRegistry() {
        defaults.set([45], forKey: "moderation_blocked_user_ids_v1_44")
        let store = ModerationStore(defaults: defaults)
        store.activate(userId: 44)
        XCTAssertTrue(BlockedContentMasking.Registry.contains(45))

        store.reset()

        XCTAssertTrue(store.blockedUserIds.isEmpty)
        XCTAssertFalse(BlockedContentMasking.Registry.contains(45))
    }

    /// Signing out must not throw the departing account's blocks away: the same
    /// person signing back in should be masked from the first frame, not from
    /// the first `GET /me/blocks`.
    func testResetLeavesThePersistedSetOnDiskForTheNextSignIn() {
        defaults.set([45], forKey: "moderation_blocked_user_ids_v1_44")
        let store = ModerationStore(defaults: defaults)
        store.activate(userId: 44)
        store.reset()

        store.activate(userId: 44)

        XCTAssertEqual(store.blockedUserIds, [45])
        XCTAssertTrue(BlockedContentMasking.Registry.contains(45))
    }

    /// Switching accounts must not carry one account's blocks into another's.
    func testSwitchingAccountsDoesNotInheritTheOtherAccountsBlocks() {
        defaults.set([45], forKey: "moderation_blocked_user_ids_v1_44")
        let store = ModerationStore(defaults: defaults)
        store.activate(userId: 44)

        store.activate(userId: 99)

        XCTAssertTrue(store.blockedUserIds.isEmpty)
        XCTAssertFalse(BlockedContentMasking.Registry.contains(45))
    }
}

// MARK: - Moderation payload decoding

final class ModerationDecodingTests: XCTestCase {

    /// The exact shape of `ListReportReasonsController.php`. The picker is
    /// populated from this and never hardcoded, because the reason list, the
    /// reportable types, WHICH reasons demand details, and the review SLA are all
    /// server-owned and arrive together.
    func testReportReasonsDecodeFromTheServerShape() throws {
        let json = Data(#"{"data":{"reasons":[{"value":"spam","key":"SPAM","label":"Spam or unwanted content"},{"value":"other","key":"OTHER","label":"Something else"}],"reportable_types":[{"value":"debt","key":"DEBT","label":"Debt"}],"details_required_for":["other"],"review_sla_hours":24}}"#.utf8)

        let decoded = try JSONDecoder().decode(APIResponse<ReportReasonsPayload>.self, from: json)

        XCTAssertEqual(decoded.data.reasons.count, 2)
        XCTAssertEqual(decoded.data.reviewSLAHours, 24)
        XCTAssertTrue(decoded.data.requiresDetails(for: "other"))
        XCTAssertFalse(decoded.data.requiresDetails(for: "spam"))
    }

    /// `details_required_for` is read, never assumed. Hardcoding "other" means a
    /// server that later demands details for `fraud` produces a 422 the user
    /// cannot fix from a form that never showed the field.
    func testDetailsRequirementIsReadFromThePayloadNotAssumed() throws {
        let json = Data(#"{"data":{"reasons":[{"value":"fraud","key":"FRAUD","label":"Fraud"}],"reportable_types":[],"details_required_for":["fraud"],"review_sla_hours":24}}"#.utf8)

        let decoded = try JSONDecoder().decode(APIResponse<ReportReasonsPayload>.self, from: json)

        XCTAssertTrue(decoded.data.requiresDetails(for: "fraud"))
        XCTAssertFalse(decoded.data.requiresDetails(for: "other"))
    }

    /// A reason the server adds later must still render — from its own `label` —
    /// rather than failing the decode and leaving an empty picker on the one
    /// screen App Review will film.
    func testUnknownReasonsStillRender() throws {
        let json = Data(#"{"data":{"reasons":[{"value":"impersonation","key":"IMPERSONATION","label":"Impersonation"}],"reportable_types":[],"details_required_for":[],"review_sla_hours":24}}"#.utf8)

        let decoded = try JSONDecoder().decode(APIResponse<ReportReasonsPayload>.self, from: json)
        let option = try XCTUnwrap(decoded.data.reasons.first)

        XCTAssertNil(option.known)
        XCTAssertEqual(option.displayLabel, "Impersonation")
    }

    /// A Report button that opens an empty sheet is the same failure as no Report
    /// button at all, so the picker has a compile-time floor.
    func testOfflineFallbackCarriesEveryKnownReason() {
        let fallback = ReportReasonsPayload.offlineFallback

        XCTAssertEqual(fallback.reasons.count, ReportReason.allCases.count)
        XCTAssertTrue(fallback.requiresDetails(for: ReportReason.other.rawValue))
    }

    /// `StoreUserBlockController.php` states the effects in the response so the
    /// confirmation dialog is rendered from the server's promise rather than
    /// invented copy. `changes_balances: false` is the one that matters —
    /// blocking someone you owe money to does not erase the debt.
    func testBlockResponseCarriesTheEffects() throws {
        let json = Data(#"{"data":{"user_id":45,"reason":"harassment","blocked_at":"2026-08-06T10:00:00+00:00","effects":{"hides_authored_text":true,"hides_conversation":true,"prevents_new_obligations":true,"changes_balances":false}}}"#.utf8)

        let decoded = try JSONDecoder().decode(APIResponse<UserBlock>.self, from: json)

        XCTAssertEqual(decoded.data.userId, 45)
        XCTAssertEqual(decoded.data.effects?.changesBalances, false)
        XCTAssertEqual(decoded.data.effects?.preventsNewObligations, true)
    }

    /// The list shape from `ListUserBlocksController.php`, which embeds the
    /// blocked user's names. This is the one place a blocked person's name is
    /// wanted rather than masked — an unblock list of anonymous rows is unusable.
    func testBlockListRowsResolveADisplayableName() throws {
        let json = Data(#"{"data":[{"user_id":45,"display_name":"Aziza","full_name":"Aziza Karimova","phone":"998901234567","reason":null,"blocked_at":"2026-08-06T10:00:00+00:00"}],"total":1}"#.utf8)

        struct Response: Decodable { let data: [UserBlock] }
        let decoded = try JSONDecoder().decode(Response.self, from: json)
        let row = try XCTUnwrap(decoded.data.first)

        XCTAssertEqual(row.userId, 45)
        XCTAssertFalse(row.resolvedDisplayName.isEmpty)
    }

    /// `full_name` is `trim()`ed server-side and can arrive empty, which must not
    /// produce a blank row with no way to tell who is being unblocked.
    func testBlockRowWithNoNameFallsBackToTheId() throws {
        let json = Data(#"{"data":[{"user_id":45,"display_name":null,"full_name":"","reason":null,"blocked_at":null}],"total":1}"#.utf8)

        struct Response: Decodable { let data: [UserBlock] }
        let decoded = try JSONDecoder().decode(Response.self, from: json)
        let row = try XCTUnwrap(decoded.data.first)

        XCTAssertFalse(row.resolvedDisplayName.isEmpty)
        XCTAssertTrue(row.resolvedDisplayName.contains("45"))
    }
}

// MARK: - The content filter's refusal is a FIELD error, never a top-level code

final class ObjectionableContentErrorTests: XCTestCase {

    /// Handoff §0.0, "two corrections": there is no response whose top-level
    /// `code` is `moderation.objectionable_content`. The envelope is always
    /// `422 validation_error` with `errors.<field>[0]`. Branching on the
    /// top-level code means the refusal is never recognised at all.
    func testObjectionableContentArrivesOnTheFieldNotTheCode() {
        let error = APIError.serverError(
            APIErrorPayload(
                status: 422,
                code: "validation_error",
                message: "Validation error.",
                fieldErrors: ["note": ["moderation.objectionable_content"]]
            )
        )

        XCTAssertEqual(ErrorMessageResolver.serverCode(for: error), "validation_error")
        XCTAssertEqual(ErrorMessageResolver.objectionableFields(in: error), ["note"])
    }

    /// A form carrying both a title and a note has to say WHICH one was rejected.
    func testEveryRejectedFieldIsNamed() {
        let error = APIError.serverError(
            APIErrorPayload(
                status: 422,
                code: "validation_error",
                fieldErrors: [
                    "title": ["moderation.objectionable_content"],
                    "note": ["moderation.objectionable_content"],
                    "amount": ["The amount must be a number."]
                ]
            )
        )

        XCTAssertEqual(ErrorMessageResolver.objectionableFields(in: error), ["note", "title"])
    }

    /// An ordinary validation failure must not be read as a content refusal, or
    /// every mistyped amount tells the user their words were objectionable.
    func testOrdinaryValidationErrorsAreNotContentRefusals() {
        let error = APIError.serverError(
            APIErrorPayload(
                status: 422,
                code: "validation_error",
                fieldErrors: ["amount": ["The amount must be a number."]]
            )
        )

        XCTAssertTrue(ErrorMessageResolver.objectionableFields(in: error).isEmpty)
    }

    /// "You already reported this" is a success from the reporter's point of
    /// view — the item is in the queue. Surfacing it as an error invites a
    /// second, pointless submission (handoff §13.7).
    func testAlreadyReportedIsRecognisedByItsCode() {
        let error = APIError.serverError(
            APIErrorPayload(status: 409, code: "moderation.report_already_submitted")
        )

        XCTAssertEqual(
            ErrorMessageResolver.serverCode(for: error),
            "moderation.report_already_submitted"
        )
    }

    /// `throttle:moderation-reports` used to drop `Retry-After`, which is why the
    /// client assumed 60 seconds. It now sends both the header and `retry_after`,
    /// so the countdown is read (handoff §0.0 ask 3).
    func testReportThrottleCarriesTheServersOwnWait() {
        let error = APIError.serverError(
            APIErrorPayload(status: 429, code: "moderation.report_rate_limited", retryAfter: 900)
        )

        XCTAssertEqual(AuthRetryAdvice.seconds(from: error), 900)
    }
}

// MARK: - The acceptance document is an instrument, not a feed

/// `ObligationAcceptanceDocument.summary` is the body of the sheet on which a
/// user accepts a debt or a consolidation. It used to be masked by ONE flag —
/// "any party this document names is blocked" — applied to every key, and that
/// broke the instrument in two ways that these tests pin down: it blanked BOTH
/// parties' legal names at once, and it blanked text the reader had typed
/// themselves.
///
/// Every payload below is the real wire shape of
/// `BuildObligationAcceptanceDocumentAction::basePayload` (wepay dev@892c3bc,
/// `:151-181`) or `BuildPairObligationConsolidationPreviewAction::execute`
/// (`:158-181`), trimmed to the keys under test.
final class ObligationAcceptanceDocumentMaskingTests: XCTestCase {

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    private func decodeDocument(_ json: String) throws -> ObligationAcceptanceDocument {
        try JSONDecoder().decode(ObligationAcceptanceDocument.self, from: Data(json.utf8))
    }

    /// Viewer 45 is the debtor; the debt was created by creditor 44, whom 45 has
    /// blocked. Party ids and names are sent together (`:161-162` beside
    /// `:174-175`), so the counterparty's words go and the two names stay.
    private let debtDocumentAuthoredByCreditor44 = #"""
    {
      "document_type":"obligation_acceptance",
      "version":"2026-05-02",
      "title":"Debt obligation acceptance",
      "source_type":1,
      "source_id":18,
      "scope_type":2,
      "scope_id":9,
      "participant_user_id":45,
      "creditor_id":44,
      "debtor_id":45,
      "amount":"50000.00",
      "amount_minor":5000000,
      "currency_code":"UZS",
      "due_date":"2026-09-01",
      "summary":{
        "title":"Ramazon uchun qarz",
        "note":"naqd berildi",
        "period":"August 2026",
        "creditor_name":"Aziza Karimova",
        "debtor_name":"Bek Toshmatov"
      },
      "debt":{"creator_id":44,"recipient_id":44,"mode":1,"split_type":2},
      "content_hash":"hash-obligation"
    }
    """#

    /// **The headline defect.** Blocking the counterparty replaced BOTH
    /// `creditor_name` and `debtor_name` with a placeholder, so the reader could
    /// not tell which side of the debt they were on — on the document they were
    /// being asked to accept.
    ///
    /// `userName()` (`BuildObligationAcceptanceDocumentAction.php:199-204`)
    /// returns `User::$full_name`: the MyID legal name. That is issued identity,
    /// not authored content, which is the position `Models/CashLoan.swift:164-174`
    /// already takes for the cash-loan agreement's `verified_name`. Both parties
    /// to an instrument stay legible on it.
    func testNeitherPartysLegalNameIsBlankedOutOfTheDocument() throws {
        BlockedContentMasking.Registry.replace(with: [44])

        let summary = try XCTUnwrap(decodeDocument(debtDocumentAuthoredByCreditor44).summary)

        XCTAssertTrue(
            summary.contains { $0.contains("Aziza Karimova") },
            "the creditor's legal name must survive a block: \(summary)"
        )
        XCTAssertTrue(
            summary.contains { $0.contains("Bek Toshmatov") },
            "the reader's own name must survive a block: \(summary)"
        )
    }

    /// A block the COUNTERPARTY made still reaches the document.
    ///
    /// Blocking is symmetric (handoff §13.8) but `GET /me/blocks` returns only the
    /// ids the viewer blocked, so when 44 is the one who blocked 45 the local
    /// registry is EMPTY and every client-side decision in the document answers
    /// "not blocked". The server's half of the symmetry is `content_hidden` on the
    /// enclosing debt — and it deliberately does not reach inside
    /// `acceptance_document`, because `content_hash` covers that exact text
    /// (§13.8.1, last paragraph). So the parent flag has to be carried in, or the
    /// row masks and the sheet beneath it prints the same words.
    func testACounterpartysBlockMasksTheDocumentEvenWithAnEmptyLocalSet() throws {
        BlockedContentMasking.Registry.replace(with: [])

        let debt = #"""
        {
          "id":18,"scope_type":2,"scope_id":9,"creator_id":44,
          "creditor_id":44,"debtor_id":45,"direction":"i_owe_them",
          "title":"[content_hidden_blocked]","content_hidden":true,
          "mode":1,"currency_code":"UZS","status":6,
          "acceptance_document":\#(debtDocumentAuthoredByCreditor44)
        }
        """#

        let decoded = try JSONDecoder().decode(Debt.self, from: Data(debt.utf8))
        let summary = try XCTUnwrap(decoded.acceptanceDocument?.summary)

        XCTAssertFalse(
            summary.contains { $0.contains("Ramazon uchun qarz") },
            "the row masked this title; the document must not reprint it: \(summary)"
        )
        XCTAssertFalse(summary.contains { $0.contains("naqd berildi") }, "\(summary)")

        // Rule 14 still holds: a block hides words, never money — and both parties
        // stay legible on the instrument.
        XCTAssertTrue(summary.contains { $0.contains("Aziza Karimova") }, "\(summary)")
        XCTAssertTrue(summary.contains { $0.contains("Bek Toshmatov") }, "\(summary)")
    }

    /// The flag must not leak across sibling decodes on the same thread.
    func testTheEnclosingFlagDoesNotOutliveTheDocumentItWrapped() throws {
        BlockedContentMasking.Registry.replace(with: [])

        let hiddenDebt = #"""
        {
          "id":18,"scope_type":2,"scope_id":9,"creator_id":44,
          "title":"[content_hidden_blocked]","content_hidden":true,
          "mode":1,"currency_code":"UZS","status":6,
          "acceptance_document":\#(debtDocumentAuthoredByCreditor44)
        }
        """#
        _ = try JSONDecoder().decode(Debt.self, from: Data(hiddenDebt.utf8))

        // A plain document decoded straight afterwards, with nothing blocked and no
        // enclosing row, must come back untouched.
        let summary = try XCTUnwrap(decodeDocument(debtDocumentAuthoredByCreditor44).summary)
        XCTAssertTrue(
            summary.contains { $0.contains("Ramazon uchun qarz") },
            "the previous decode's flag leaked: \(summary)"
        )
    }

    /// The other half of the same payload still masks. Guideline 1.2 is about
    /// text a user typed, and `summary.title/note/period` is exactly that —
    /// copied off the debt row (`:171-173` ← `:106-108`) whose author the
    /// payload names as `debt.creator_id` (`:113`).
    func testTheBlockedCounterpartysAuthoredTextIsStillWithheld() throws {
        BlockedContentMasking.Registry.replace(with: [44])

        let summary = try XCTUnwrap(decodeDocument(debtDocumentAuthoredByCreditor44).summary)

        XCTAssertFalse(summary.contains { $0.contains("Ramazon uchun qarz") })
        XCTAssertFalse(summary.contains { $0.contains("naqd berildi") })
        XCTAssertFalse(summary.contains { $0.contains("August 2026") })
        XCTAssertEqual(
            summary.filter { $0.contains(BlockedContentMasking.placeholder) }.count,
            3,
            "title, note and period — and nothing else: \(summary)"
        )
    }

    /// With nothing blocked the document is untouched, so the masking cannot be
    /// mistaken for the decoder dropping fields.
    func testAnUnblockedDocumentIsRenderedInFull() throws {
        BlockedContentMasking.Registry.replace(with: [])

        let summary = try XCTUnwrap(decodeDocument(debtDocumentAuthoredByCreditor44).summary)

        XCTAssertFalse(summary.contains { $0.contains(BlockedContentMasking.placeholder) })
        XCTAssertTrue(summary.contains { $0.contains("Ramazon uchun qarz") })
    }

    /// Viewer 45 created the expense and is a participant in it; 44 paid, so 44 is
    /// the creditor (`:36`). 45 blocks 44. Under the old whole-document flag the
    /// reader's OWN title, note and period were blanked off the sheet they were
    /// signing, because 44 appeared in the party list. `expense.creator_id`
    /// (`:60`) is the attribution that fixes it.
    func testTheReadersOwnWordsSurviveBlockingTheCounterparty() throws {
        BlockedContentMasking.Registry.replace(with: [44])

        let summary = try XCTUnwrap(decodeDocument(#"""
        {
          "document_type":"obligation_acceptance",
          "version":"2026-05-02",
          "source_type":2,
          "participant_user_id":45,
          "creditor_id":44,
          "debtor_id":45,
          "amount":"50000.00",
          "amount_minor":5000000,
          "currency_code":"UZS",
          "summary":{
            "title":"Ofis suvi",
            "note":"men to'ladim",
            "creditor_name":"Aziza Karimova",
            "debtor_name":"Bek Toshmatov"
          },
          "expense":{"creator_id":45,"paid_by_user_id":44,"planned_amount":"50000.00","split_type":2},
          "content_hash":"hash-expense"
        }
        """#).summary)

        XCTAssertFalse(
            summary.contains { $0.contains(BlockedContentMasking.placeholder) },
            "nothing on this document was written by the blocked party: \(summary)"
        )
        XCTAssertTrue(summary.contains { $0.contains("Ofis suvi") })
        XCTAssertTrue(summary.contains { $0.contains("men to'ladim") })
    }

    /// A consolidation proposal's `summary.title` is the requester's own input
    /// (`PreviewPairObligationConsolidationController.php:37` →
    /// `BuildPairObligationConsolidationPreviewAction.php:155, :168`) and the
    /// document names them at `:163`. The requester blocking the reviewer must
    /// not blank the proposal they themselves composed.
    func testAConsolidationProposalKeepsTheRequestersOwnTitle() throws {
        BlockedContentMasking.Registry.replace(with: [44])

        let summary = try XCTUnwrap(decodeDocument(consolidationProposalRequestedBy45).summary)

        XCTAssertTrue(
            summary.contains { $0.contains("Hammasini birlashtiramiz") },
            "the requester wrote this title: \(summary)"
        )
    }

    /// The mirror image: the reviewer reads the same proposal, and the requester
    /// who typed the title is the person they blocked.
    func testAConsolidationProposalWithholdsABlockedRequestersTitle() throws {
        BlockedContentMasking.Registry.replace(with: [45])

        let summary = try XCTUnwrap(decodeDocument(consolidationProposalRequestedBy45).summary)

        XCTAssertFalse(summary.contains { $0.contains("Hammasini birlashtiramiz") })
        XCTAssertTrue(summary.contains { $0.contains(BlockedContentMasking.placeholder) })
    }

    private let consolidationProposalRequestedBy45 = #"""
    {
      "document_type":"obligation_consolidation_proposal",
      "version":"2026-05-03",
      "title":"Pair obligation consolidation proposal",
      "pair_id":9,
      "requester_id":45,
      "reviewer_id":44,
      "debtor_id":45,
      "creditor_id":44,
      "summary":{
        "title":"Hammasini birlashtiramiz",
        "period":"August 2026",
        "due_date":"2026-09-01",
        "source_items_count":3
      },
      "target_currency_code":"UZS",
      "target_amount":"50000.00",
      "target_amount_minor":5000000,
      "content_hash":"hash-consolidation"
    }
    """#

    /// Contract rule 14, on the object branch: `due_date` and
    /// `source_items_count` are facts about the obligation, not anybody's words,
    /// and they survive a block the same way every amount and currency does.
    func testDatesAndCountsAreNeverRedacted() throws {
        BlockedContentMasking.Registry.replace(with: [45, 44])

        let summary = try XCTUnwrap(decodeDocument(consolidationProposalRequestedBy45).summary)

        XCTAssertTrue(
            summary.contains { $0.contains("2026-09-01") },
            "the due date is a fact, not a sentence: \(summary)"
        )
        XCTAssertEqual(
            summary.filter { $0.contains(BlockedContentMasking.placeholder) }.count,
            2,
            "only title and period — the count line must stay: \(summary)"
        )
    }

    /// The flat `[String]` branch used to replace EVERY line with the
    /// placeholder, which redacts money off a document being signed the moment a
    /// server pre-composes its summary. No producer sends this shape today —
    /// both send an object (`:170` / `:167`) — but the branch is the client's
    /// forward compatibility, and as written it broke the invariant it exists to
    /// protect.
    func testAPreComposedSummaryNeverRedactsAnAmount() throws {
        BlockedContentMasking.Registry.replace(with: [44, 45])

        let summary = try XCTUnwrap(decodeDocument(#"""
        {
          "document_type":"obligation_acceptance",
          "participant_user_id":45,
          "creditor_id":44,
          "debtor_id":45,
          "summary":["Amount: 5 000 000 UZS","Due: 2026-09-01","Creditor: Aziza Karimova"],
          "debt":{"creator_id":44,"recipient_id":44,"mode":1,"split_type":2},
          "content_hash":"hash-flat"
        }
        """#).summary)

        XCTAssertEqual(
            summary,
            ["Amount: 5 000 000 UZS", "Due: 2026-09-01", "Creditor: Aziza Karimova"]
        )
    }

    /// Rule 13 survives every exemption above: a name is no longer masked on a
    /// block, but if the server ever substitutes the wire sentinel into one, the
    /// literal must still never reach a label. It resolves to the PERSON
    /// placeholder, so the line still reads as a party rather than as a redacted
    /// note.
    func testTheWireSentinelNeverReachesTheDocumentEvenInANameField() throws {
        BlockedContentMasking.Registry.replace(with: [])

        let summary = try XCTUnwrap(decodeDocument(#"""
        {
          "document_type":"obligation_acceptance",
          "participant_user_id":45,
          "creditor_id":44,
          "debtor_id":45,
          "summary":{
            "creditor_name":"[content_hidden_blocked]",
            "debtor_name":"Bek Toshmatov"
          },
          "debt":{"creator_id":44,"recipient_id":44,"mode":1,"split_type":2},
          "content_hash":"hash-sentinel"
        }
        """#).summary)

        XCTAssertFalse(summary.contains { $0.contains(BlockedContentMasking.sentinel) })
        XCTAssertTrue(summary.contains { $0.contains(BlockedContentMasking.blockedPersonPlaceholder) })
        XCTAssertTrue(summary.contains { $0.contains("Bek Toshmatov") })
    }

    /// A payload that attributes nothing — no `debt`, no `expense`, no
    /// `requester_id` — falls back to the pre-attribution rule rather than
    /// rendering a blocked party's words in full. Attribution is an improvement
    /// on the old behaviour, never a hole in it.
    func testAnUnattributablePayloadStillFailsClosed() throws {
        BlockedContentMasking.Registry.replace(with: [44])

        let summary = try XCTUnwrap(decodeDocument(#"""
        {
          "participant_user_id":45,
          "creditor_id":44,
          "debtor_id":45,
          "summary":{"title":"Ramazon uchun qarz","creditor_name":"Aziza Karimova"},
          "content_hash":"hash-legacy"
        }
        """#).summary)

        XCTAssertFalse(summary.contains { $0.contains("Ramazon uchun qarz") })
        XCTAssertTrue(
            summary.contains { $0.contains("Aziza Karimova") },
            "failing closed applies to words, never to a party's identity: \(summary)"
        )
    }
}

/// `masked_fields[]` — the per-key answer that replaced the row-level
/// `content_hidden` (handoff §13.8), and the workaround it let us retire.
final class MaskedFieldsTests: XCTestCase {

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    private func decodeDebt(_ json: String) throws -> Debt {
        try JSONDecoder().decode(Debt.self, from: Data(json.utf8))
    }

    private func decodeHistoryItem(_ json: String) throws -> PairHistoryItem {
        try JSONDecoder().decode(PairHistoryItem.self, from: Data(json.utf8))
    }

    /// The defect §13.8 records: the flag used to rise whenever the AUTHOR was
    /// blocked even when every listed key was null, so a row that hid nothing
    /// still told the client to hide. A null field is absent content, not
    /// withheld content.
    func testAnEmptyMaskedFieldsListMeansNothingWasHidden() throws {
        let debt = try decodeDebt(
            #"{"id":1,"creator_id":44,"title":"Lunch","note":null,"content_hidden":true,"masked_fields":[],"status":2}"#
        )
        XCTAssertFalse(debt.contentHidden, "masked_fields is authoritative when present")
        XCTAssertEqual(debt.title, "Lunch")
    }

    /// Per key, not per row: a sibling key being masked must not take the others
    /// with it.
    func testOnlyTheKeysNamedInMaskedFieldsAreReplaced() throws {
        let debt = try decodeDebt(
            #"{"id":1,"creator_id":44,"title":"[content_hidden_blocked]","note":"kept","period":"August","content_hidden":true,"masked_fields":["title"],"status":2}"#
        )
        XCTAssertTrue(debt.contentHidden)
        XCTAssertNotEqual(debt.title, "[content_hidden_blocked]", "the sentinel is never printed")
        XCTAssertEqual(debt.note, "kept")
        XCTAssertEqual(debt.period, "August")
    }

    /// A server too old to send `masked_fields` must behave exactly as before.
    func testAbsentMaskedFieldsFallsBackToTheRowFlag() throws {
        let debt = try decodeDebt(
            #"{"id":1,"creator_id":44,"title":"Lunch","note":"kept","content_hidden":true,"status":2}"#
        )
        XCTAssertTrue(debt.contentHidden)
        XCTAssertNotEqual(debt.title, "Lunch")
        XCTAssertNotEqual(debt.note, "kept")
    }

    /// THE WORKAROUND §13.8 says can come out. `content_hidden` folds two authors
    /// into one bool on a consolidation row — requester (title) OR reviewer
    /// (rejection_reason) — so a genuinely masked `rejection_reason` used to flag
    /// a row whose title belongs to the READER. The timeline had to force
    /// `serverFlagged: false` on that row type to stop hiding the requester's own
    /// words from them. `masked_fields` answers per key, so the exception is gone.
    func testConsolidationRowsAreTrustedOncePerKeyMaskingArrives() throws {
        let row = try decodeHistoryItem(
            #"{"type":"obligation_consolidation","id":7,"requester_id":44,"title":"Merge our debts","content_hidden":true,"masked_fields":["rejection_reason"]}"#
        )
        XCTAssertEqual(
            row.title,
            "Merge our debts",
            "only rejection_reason was masked — the requester's own title must survive"
        )
        XCTAssertEqual(PairTimelineBlockedText.title(of: row), "Merge our debts")

        // And it still masks when the title really is the masked key.
        let masked = try decodeHistoryItem(
            #"{"type":"obligation_consolidation","id":8,"requester_id":44,"title":"[content_hidden_blocked]","content_hidden":true,"masked_fields":["title"]}"#
        )
        XCTAssertNotEqual(masked.title, "[content_hidden_blocked]")
        XCTAssertTrue(masked.contentHidden)
    }

    /// The local blocked-id set stays the defence for the four §13.8.1 surfaces
    /// the server still does not mask at all — `masked_fields` only sharpens the
    /// server arm, it does not replace the client one.
    func testTheLocalBlockedSetStillMasksWhenTheServerSaysNothing() throws {
        BlockedContentMasking.Registry.replace(with: [44])
        let debt = try decodeDebt(
            #"{"id":1,"creator_id":44,"title":"Lunch","period":"August","masked_fields":[],"status":2}"#
        )
        XCTAssertNotEqual(debt.title, "Lunch")
        XCTAssertNotEqual(debt.period, "August", "§13.8.1 row 3: period is unmasked on list and show")
    }
}

/// §0.0.14 took three keys out of the HASHED acceptance document, and §0.0.7
/// localized the prose that is left.
final class AcceptanceDocumentContractTests: XCTestCase {
    func testTheDocumentPinsItsOwnLanguageAndRendersServerProseVerbatim() throws {
        let document = try JSONDecoder().decode(
            ObligationAcceptanceDocument.self,
            from: Data(#"""
            {"content_hash":"abc","version":"2026-08-10","document_type":"obligation_acceptance",
             "display_locale":"ru","acceptance_text":"Я подтверждаю","checkbox_label":"Принимаю",
             "legal_note":"Это обычная запись."}
            """#.utf8)
        )

        // The locale the POST must pin `X-Locale` to: each language hashes
        // differently, so this is what `content_hash` identifies.
        XCTAssertEqual(document.displayLocale, "ru")

        // Verbatim (contract rule 6). The client used to substitute its own
        // catalogue here because the server built the prose in English only.
        XCTAssertEqual(document.acceptanceText, "Я подтверждаю")
        XCTAssertEqual(document.legalNote, "Это обычная запись.")
        XCTAssertEqual(document.checkboxLabelOrDefault, "Принимаю")

        // And the evidence row records the language actually read, not whatever
        // the app happened to be set to when the POST went out.
        let request = ParticipantDecisionRequest.accept(documentHash: "abc", documentLocale: "ru")
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )
        XCTAssertEqual(object["locale"] as? String, "ru")
        XCTAssertEqual(object["accepted_obligation_document_hash"] as? String, "abc")
        // §0.0.8: validated nowhere, read nowhere — stop sending it.
        XCTAssertNil(object["accepted_obligation_terms"])
    }

    /// The ru→en downgrade §0.0.7 tells us to drop. Its failure mode is SILENT:
    /// leaving it in place after the backend ships `ru` costs no error at all —
    /// the server renders and hashes the English document, the POST matches, and
    /// Russian users keep signing English forever.
    func testRussianAsksForRussian() {
        XCTAssertEqual(APIClientHeaders.localeValue(for: .russian), "ru")
        XCTAssertEqual(APIClientHeaders.localeValue(for: .uzbek), "uz")
        XCTAssertEqual(APIClientHeaders.localeValue(for: .english), "en")
    }
}

// MARK: - A Cyrillic reader folds to Uzbek, never to English

/// `uz-Cyrl` is a language the picker offers and the device can default to, but
/// there is no `uz-Cyrl.lproj` — `lprojName` is the fold, and any lookup keyed on
/// `rawValue` instead drops the Cyrillic reader to English without saying so.
final class CyrillicLanguageFoldTests: XCTestCase {

    /// The placeholder resolves through `Bundle.main` at DECODE time, spelled out
    /// rather than routed through `LocalizationManager` because that method is
    /// private — which is how it came to walk `rawValue` while the manager walked
    /// `lprojName`.
    func testTheMaskPlaceholderFoldsToUzbekForACyrillicReader() throws {
        // The resolve reads `Bundle.main` directly rather than through an
        // injectable bundle, so with no catalogue in the host bundle every
        // language would answer the key itself and the fold below would be
        // asserted against nothing.
        try XCTSkipIf(
            Bundle.main.path(
                forResource: LocalizationManager.Language.uzbek.lprojName,
                ofType: "lproj"
            ) == nil,
            "uz.lproj is not in the test host bundle"
        )

        let defaults = UserDefaults.standard
        let original = defaults.string(forKey: AppPreferenceKey.appLanguage)
        defer {
            if let original {
                defaults.set(original, forKey: AppPreferenceKey.appLanguage)
            } else {
                defaults.removeObject(forKey: AppPreferenceKey.appLanguage)
            }
        }

        func placeholders(
            for language: LocalizationManager.Language
        ) -> (content: String, person: String) {
            defaults.set(language.rawValue, forKey: AppPreferenceKey.appLanguage)
            return (BlockedContentMasking.placeholder, BlockedContentMasking.blockedPersonPlaceholder)
        }

        let english = placeholders(for: .english)
        let uzbek = placeholders(for: .uzbek)
        let cyrillic = placeholders(for: .uzbekCyrillic)

        // Without this the assertions below would pass on a bundle that resolves
        // nothing at all, which is the one way they could prove nothing.
        XCTAssertNotEqual(uzbek.content, english.content, "uz.lproj must actually resolve")

        XCTAssertEqual(cyrillic.content, uzbek.content, "uz-Cyrl has no catalogue; it folds to uz.lproj")
        XCTAssertEqual(cyrillic.person, uzbek.person)
    }

    private let shippedTermsContentHash =
        "21a6948d15016594b3ce74d49faeb08a9118b46821201f415466a8d7f63051a6"

    private func makeTermsDocument(contentHash: String) -> LegalDocument {
        LegalDocument(
            code: BundledLegalTerms.code,
            type: "public_offer",
            version: BundledLegalTerms.version,
            title: "Qarz-Qurs Public Offer and Personal Data Consent",
            acceptanceText: "By continuing, I confirm that I have read and agree to the Qarz-Qurs Public Offer.",
            summary: ["I agree to the Qarz-Qurs public offer and app terms."],
            bodyFormat: "markdown",
            body: "# Qarz-Qurs Public Offer and Personal Data Consent",
            contentHash: contentHash,
            requiresReacceptance: true,
            effectiveAt: nil,
            publishedAt: nil
        )
    }

    /// The consent screen is the first one in the app, and a reader who picked
    /// "Ўзбекча" was being asked to tick four boxes under the server's English —
    /// with the bundled Uzbek rendering sitting unused because the table is keyed
    /// by `.lproj` name. Both hashes are covered: the served document and the
    /// offline copy shown when the fetch fails.
    func testCyrillicReadersGetTheBundledUzbekTerms() {
        for contentHash in [shippedTermsContentHash, BundledLegalTerms.unavailableContentHash] {
            let terms = makeTermsDocument(contentHash: contentHash)
            let cyrillic = terms.display(in: .uzbekCyrillic)
            let latin = terms.display(in: .uzbek)

            XCTAssertTrue(cyrillic.isTranslation, "\(contentHash) fell back to the server's English")
            XCTAssertEqual(cyrillic.title, latin.title)
            XCTAssertEqual(cyrillic.acceptanceText, latin.acceptanceText)
            XCTAssertEqual(cyrillic.summary, latin.summary)
            XCTAssertNotEqual(cyrillic.title, terms.title)
        }
    }

    /// Nothing here touches the original: acceptance is still recorded against
    /// the English document byte-for-byte, and an English reader still reads it.
    func testEnglishStillRendersTheServersOwnText() {
        let terms = makeTermsDocument(contentHash: shippedTermsContentHash)
        let english = terms.display(in: .english)

        XCTAssertFalse(english.isTranslation)
        XCTAssertEqual(english.title, terms.title)
    }
}

// MARK: - Duplicate copies words, and a mask is not words

/// Masking runs at DECODE, so a blocked creator's `title`, `note` and `period`
/// already hold the redaction placeholder by the time a duplicate seeds a form.
/// Copying it verbatim would post the redaction back as the duplicating user's
/// own words — a real expense titled "Content hidden", shown to every
/// participant and printed into the acceptance document they sign. The debt twin
/// has guarded this since `DuplicatePrefillText`; the expense twin did not.
final class ExpenseDuplicatePrefillMaskingTests: XCTestCase {

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: [])
        super.tearDown()
    }

    /// Expense 31 was created by 44, whom the reader (45) has blocked.
    private func decodeExpense() throws -> Expense {
        let dict: [String: Any] = [
            "id": 31,
            "scope_type": 2,
            "scope_id": 9,
            "creator_id": 44,
            "title": "Ramazon uchun ovqat",
            "note": "naqd berildi",
            "period": "Avgust 2026",
            "status": 3,
            "split_type": 1,
            "planned_amount": "50000.00",
            "currency_code": "UZS"
        ]
        return try JSONDecoder().decode(
            Expense.self,
            from: JSONSerialization.data(withJSONObject: dict)
        )
    }

    func testDuplicatingABlockedCreatorsExpenseSeedsEmptyWords() throws {
        BlockedContentMasking.Registry.replace(with: [44])
        let expense = try decodeExpense()
        XCTAssertEqual(expense.title, BlockedContentMasking.placeholder, "precondition: decode masked it")

        let group = CreateGroupExpenseDraft.duplicating(expense, currentUserId: 45)
        XCTAssertEqual(group.title, "")
        XCTAssertEqual(group.note, "")
        XCTAssertEqual(group.period, "")
        // Money is not words: the amount is the one thing a mask never touches.
        XCTAssertFalse(group.amount.isEmpty)

        let pair = CreatePairExpenseDraft.duplicating(expense, currentUserId: 45)
        XCTAssertEqual(pair.title, "")
        XCTAssertEqual(pair.note, "")
        XCTAssertEqual(pair.period, "")
        XCTAssertFalse(pair.amount.isEmpty)
    }

    /// The guard must cost nothing to the ordinary case it sits in front of.
    func testDuplicatingAnUnmaskedExpenseStillCopiesItsWords() throws {
        BlockedContentMasking.Registry.replace(with: [])
        let expense = try decodeExpense()

        let group = CreateGroupExpenseDraft.duplicating(expense, currentUserId: 45)
        XCTAssertEqual(group.title, "Ramazon uchun ovqat")
        XCTAssertEqual(group.note, "naqd berildi")
        XCTAssertEqual(group.period, "Avgust 2026")

        let pair = CreatePairExpenseDraft.duplicating(expense, currentUserId: 45)
        XCTAssertEqual(pair.title, "Ramazon uchun ovqat")
        XCTAssertEqual(pair.note, "naqd berildi")
        XCTAssertEqual(pair.period, "Avgust 2026")
    }
}
