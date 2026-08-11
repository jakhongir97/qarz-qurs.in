import Foundation

struct Pair: Codable, Identifiable, Hashable {
    let id: Int
    let userMinId: Int?
    let userMaxId: Int?
    let other: PairUser?
    let users: [PairUser]?
    let currentUserOwesSum: Int?
    let currentUserTakesSum: Int?
    /// The currency `current_user_owes_sum` / `current_user_takes_sum` are stated
    /// in — NOT the currency of any individual obligation.
    ///
    /// `ShowPairAction.php:41-55,72` picks `config('currency.default_code')` as
    /// `$balancesCurrency` and `sumRemainingForActor` (`:90-117`) runs every open
    /// obligation through `CurrencyConverter::convertMinor(..., $balancesCurrency)`
    /// before adding it, so the two scalars are an FX-converted total and carry no
    /// currency of their own. `ShowPairController.php:19-21` nests the action's
    /// array under `pair`, which is why this decodes at the pair's top level.
    ///
    /// Anything that prefills money from those scalars has to label and send this
    /// code; the hardcoded "UZS" it replaced was a guess that reached the wire.
    let balancesCurrencyCode: String?
    let currentUserOwesByCurrency: [String: Int]?
    let currentUserTakesByCurrency: [String: Int]?
    let currentUserObligations: PairCurrentUserObligations?
    let createdAt: String?
    let updatedAt: String?
    /// `is_blocked` on a `GET /pairs` row (handoff §13.8).
    ///
    /// `ListPairsAction.php:64,70-76` computes it from the viewer's block set and
    /// replaces `other.full_name` with the sentinel in the same breath — but it
    /// deliberately KEEPS the row: dropping it would strand an outstanding
    /// obligation with no screen left to settle it from, and contract rule 14 is
    /// that a block hides words, never money. So this is a *presentation* signal
    /// only. The Chats list reads it to move the row into a collapsed "Blocked"
    /// section; nothing may filter on it.
    ///
    /// Every other pair payload (`GET /pairs/{id}`, the `pair` block of
    /// `/pairs/{id}/history`) omits the key, so an absent flag reads as "not
    /// blocked" rather than failing the decode.
    let isBlocked: Bool

    enum CodingKeys: String, CodingKey {
        case id, other, users
        case isBlocked = "is_blocked"
        case userMinId = "user_min_id"
        case userMaxId = "user_max_id"
        case balancesCurrencyCode = "balances_currency_code"
        case currentUserOwesSum = "current_user_owes_sum"
        case currentUserTakesSum = "current_user_takes_sum"
        case currentUserOwesByCurrency = "current_user_owes_by_currency"
        case currentUserTakesByCurrency = "current_user_takes_by_currency"
        case currentUserObligations = "current_user_obligations"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        userMinId = try container.decodeIfPresent(Int.self, forKey: .userMinId)
        userMaxId = try container.decodeIfPresent(Int.self, forKey: .userMaxId)
        other = try container.decodeIfPresent(PairUser.self, forKey: .other)
        users = try container.decodeIfPresent([PairUser].self, forKey: .users)
        currentUserObligations = try container.decodeIfPresent(
            PairCurrentUserObligations.self,
            forKey: .currentUserObligations
        )
        currentUserOwesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserOwesSum)
            ?? currentUserObligations?.owes
        currentUserTakesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserTakesSum)
            ?? currentUserObligations?.takes
        // Same precedence as the sums above: the top-level key when the payload
        // is a real `ShowPairAction` snapshot, the nested obligations block for
        // the leaner shapes that only carry `current_user_obligations`.
        balancesCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .balancesCurrencyCode)
        ) ?? currentUserObligations?.currencyCode
        let topLevelOwesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserOwesByCurrency
        )
        let topLevelTakesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserTakesByCurrency
        )
        currentUserOwesByCurrency = topLevelOwesByCurrency ?? currentUserObligations?.owesByCurrency
        currentUserTakesByCurrency = topLevelTakesByCurrency ?? currentUserObligations?.takesByCurrency
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
        isBlocked = Self.decodeFlag(from: container, forKey: .isBlocked) ?? false
    }

    /// Tolerant like every other flag in this app: `is_blocked` leaves the server
    /// as a PHP bool (`ListPairsAction.php:76`), but a serializer that renders it
    /// as 0/1 or "true" must cost one collapsed section, not the whole pair list.
    private static func decodeFlag(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> Bool? {
        if let value = try? container.decode(Bool.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return value != 0
        }
        if let value = try? container.decode(String.self, forKey: key) {
            switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes": return true
            case "0", "false", "no": return false
            default: return nil
            }
        }
        return nil
    }
}

struct PairCurrentUserObligations: Codable, Hashable {
    let takes: Int?
    let owes: Int?
    let currencyCode: String?
    let takesByCurrency: [String: Int]?
    let owesByCurrency: [String: Int]?

    private enum CodingKeys: String, CodingKey {
        case takes, owes
        case currencyCode = "currency_code"
        case takesByCurrency = "takes_by_currency"
        case owesByCurrency = "owes_by_currency"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        takes = try container.decodeMinorUnitsIfPresent(forKey: .takes)
        owes = try container.decodeMinorUnitsIfPresent(forKey: .owes)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        takesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .takesByCurrency
        )
        owesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .owesByCurrency
        )
    }
}

struct PairUser: Codable, Hashable, Identifiable {
    let id: Int
    let fullName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case fullName = "full_name"
    }

    /// The name is masked against this user's own id — nobody else authored it.
    ///
    /// `GET /pairs` already substitutes the sentinel here
    /// (`ListPairsAction.php:70-73`), so the sentinel branch of
    /// `BlockedContentMasking` covers that endpoint even before the block set has
    /// been refreshed. Every OTHER payload that nests a `PairUser` sends the name
    /// verbatim — including the borrow-request rows of handoff §13.8.1, the one
    /// leak that exposes the *name* rather than only the text and carries no
    /// `content_hidden` flag at all — which is what the local blocked-id set is
    /// for. Masking in the initializer means the pair partner is hidden on every
    /// surface that reads a `PairUser` at once, instead of on the subset of the
    /// ~20 name render sites somebody remembers to patch.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedId = try container.decode(Int.self, forKey: .id)
        id = decodedId
        fullName = BlockedContentMasking.maskAuthoredName(
            try container.decodeIfPresent(String.self, forKey: .fullName),
            authorId: decodedId
        )
    }
}

struct PairListResponse: Decodable {
    let data: [Pair]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Pair>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct PairEnvelope: Codable {
    let pair: Pair
}

struct PairDueSummary: Codable, Hashable {
    let pairId: Int
    let actorId: Int
    let otherUserId: Int
    let currencyCode: String?
    let totalDue: Int
    let totalDueByCurrency: [String: Int]

    enum CodingKeys: String, CodingKey {
        case pairId = "pair_id"
        case actorId = "actor_id"
        case otherUserId = "other_user_id"
        case currencyCode = "currency_code"
        case totalDue = "total_due"
        case totalDueByCurrency = "total_due_by_currency"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pairId = try container.decode(Int.self, forKey: .pairId)
        actorId = try container.decode(Int.self, forKey: .actorId)
        otherUserId = try container.decode(Int.self, forKey: .otherUserId)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        totalDue = try container.decodeMinorUnits(forKey: .totalDue)
        totalDueByCurrency =
            CurrencyMinorUnitsSupport.decodeIfPresent(from: container, forKey: .totalDueByCurrency)
            ?? [:]
    }
}

struct PairHistoryResponse: Decodable {
    let pair: Pair?
    let due: PairDueSummary?
    let data: [PairHistoryItem]
    let pagination: PairHistoryPagination?

    private enum CodingKeys: String, CodingKey {
        case pair
        case due
        case data
        case pagination
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pair = try container.decodeIfPresent(Pair.self, forKey: .pair)
        due = try container.decodeIfPresent(PairDueSummary.self, forKey: .due)
        // Lenient like every other money list: the merged timeline is the
        // thread's single source (handoff §5.4), so one row this build cannot
        // read must cost that row, not the whole screen.
        data = LenientArrayDecoding.decode(PairHistoryItem.self, from: container, forKey: .data) ?? []
        pagination = try container.decodeIfPresent(PairHistoryPagination.self, forKey: .pagination)
    }
}

struct PairHistoryPagination: Decodable, Hashable {
    let limit: Int?
    let nextCursor: String?
    let hasMore: Bool
    let total: Int?

    private enum CodingKeys: String, CodingKey {
        case limit
        case nextCursor = "next_cursor"
        case hasMore = "has_more"
        case total
        case hasMorePages = "has_more_pages"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        limit = Self.decodeIntIfPresent(from: container, forKey: .limit)
        nextCursor = try container.decodeIfPresent(String.self, forKey: .nextCursor)
        total = Self.decodeIntIfPresent(from: container, forKey: .total)
        hasMore = Self.decodeBoolIfPresent(from: container, forKey: .hasMore)
            ?? Self.decodeBoolIfPresent(from: container, forKey: .hasMorePages)
            ?? (nextCursor?.isEmpty == false)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    private static func decodeBoolIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Bool? {
        if let boolValue = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue != 0
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }
}

struct PairHistoryItem: Decodable, Identifiable, Hashable {
    let type: String
    let id: Int
    let pairId: Int?
    let eventAt: String?
    let detailUrl: String?
    let title: String
    let amount: Int?
    let currencyCode: String?
    let status: Int?
    let statusLabel: String?
    /// Viewer-relative direction of a debt row: `they_owe_me` / `i_owe_them`.
    /// `GetPairHistoryAction.php:165` builds it with
    /// `DebtDirectionEnum::forViewer($actorId, $debt->recipient_id)`, where
    /// `$actorId` is the user who asked, so it is already stated from this
    /// reader's side and needs no id comparison. Only debt rows carry it.
    let direction: String?
    /// `mode` (`GetPairHistoryAction.php:166`). Load-bearing next to `direction`:
    /// `DebtDirectionEnum`'s own docblock says it "describes the obligation that
    /// materializes when the counterparty accepts (the collect phase). For
    /// REPAY_EXACT debts a reverse obligation is created afterwards." So on a
    /// REPAY_EXACT row the direction is true of the first leg only, and the
    /// second leg runs the other way — which is why the chat suppresses the
    /// who-owes-whom line there rather than stating half a story as the whole.
    let mode: DebtMode?
    /// `creator_id` — who recorded the row. Expense rows (`:126`), debt rows
    /// (`:161`) and borrow rows (`BuildBorrowRequestDataAction`) all send it;
    /// consolidation rows send `requester_id` instead and cash rows send
    /// `payer_id`, so it stays nil there.
    let creatorId: Int?
    /// `requester_id` — the author of a consolidation row's `title` and `period`.
    /// Consolidation rows carry no `creator_id` at all
    /// (`GetPairHistoryAction.php:286-287` sends `requester_id`/`reviewer_id`
    /// instead), so without this the one row type that summarizes every other
    /// debt in the thread had no id to mask its text against on the client side.
    /// nil on every other row type.
    let requesterId: Int?
    /// `content_hidden` (handoff §13.8): the server withheld at least one
    /// authored field on this row.
    ///
    /// Row-level, never per-field. `GetPairHistoryAction.php:139-156` runs each
    /// author rule in `AUTHORED_TEXT` (`:44-58`) and ORs the per-call flags
    /// together, precisely because a row can carry text from both parties — a
    /// consolidation's `title` is the requester's while its `rejection_reason` is
    /// the reviewer's. So this says "something here is hidden", which is why it
    /// is only ever passed as the second signal beside an author id.
    let contentHidden: Bool
    /// `masked_fields[]` — exactly which keys the server replaced (handoff §13.8).
    /// Nil when the payload states none, which is what keeps the pre-§13.8
    /// fallbacks reachable.
    let maskedFields: Set<String>?
    /// Absolute participant ids, the fallback when `direction` is absent.
    /// Debt rows: `creditor_id` = `recipient_id` (`:162`), `debtor_id` = the
    /// first participant (`:164`). Consolidation rows: `:218-219`. `debtor_id`
    /// is emitted as `?? 0` when a debt has no participant row yet, so a
    /// non-positive id is not an identity and decodes to nil.
    let creditorId: Int?
    let debtorId: Int?
    /// Consolidation rows price themselves in the target currency and never
    /// send `amount`/`currency_code`: `:225-227` emit `target_currency_code`,
    /// `target_amount` (major-unit decimal string) and `target_amount_minor`.
    /// Without these the row that replaces every other debt showed no money.
    let targetAmount: Int?
    let targetCurrencyCode: String?
    /// Debt (`:169`) and expense (`:130`) rows only. The pair create endpoints
    /// force this to true when the `obligations.legalization.pair_required`
    /// flag is on (`CreatePairDebtController.php:43-46,:90`), and the same flag
    /// turns the request field into `['sometimes','accepted']` — a client that
    /// posts `false` gets a 422. So this is read-only here by design: the
    /// timeline reports what the server decided instead of offering a toggle
    /// the server would refuse.
    let legalizationRequested: Bool?
    /// The agreed date, on the two row types that have one: debt rows
    /// (`GetPairHistoryAction.php:168`) and expense rows (`:129`). Every other
    /// row type omits it, so it stays nil there.
    let dueDate: String?
    /// The lateness bucket the backend computes from that date
    /// (`OverdueBucket::payload` — same `bucket`/`due_date`/`days_overdue` shape
    /// every balance row already carries), on the same two row types
    /// (`:170`, `:131`). Decoded through the shared `OverdueMetadata` so the
    /// timeline speaks the same lateness vocabulary as the detail screens; the
    /// English `label` inside it is never rendered, only the bucket token.
    let overdue: OverdueMetadata?
    let borrowRequest: BorrowRequest?
    let cashPaymentRequest: CashPaymentRequest?

    /// The money the row actually carries: `amount` for expense/debt/borrow/
    /// cash rows, the consolidated target for consolidation rows.
    var displayAmount: Int? { amount ?? targetAmount }

    /// The currency that goes with `displayAmount`, so a consolidation total is
    /// never formatted under the default code.
    var displayCurrencyCode: String? { currencyCode ?? targetCurrencyCode }

    var stableId: String { "\(normalizedType)-\(id)-\(eventAt ?? "")" }

    var logicalId: String { "\(normalizedType)-\(id)" }

    var normalizedType: String {
        type
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()
    }

    var canOpenDetail: Bool {
        normalizedType == "expense" ||
            normalizedType == "debt" ||
            normalizedType == "obligation_consolidation"
    }

    /// Whoever typed this row's `title`, as the server's own masking rules define
    /// it: expense/debt/borrow rows are attributed to `creator_id`, consolidation
    /// rows to `requester_id` (`GetPairHistoryAction.php:44-58`). Cash rows author
    /// no title and stay nil. Exposed so the timeline can attribute the parts of a
    /// card that are composed rather than decoded — the borrow direction sentence,
    /// the byline and the avatar — without re-deriving the rule.
    var authorId: Int? { creatorId ?? requesterId }

    private enum CodingKeys: String, CodingKey {
        case type
        case id
        case pairId = "pair_id"
        case eventAt = "event_at"
        case detailUrl = "detail_url"
        case title
        case amount
        case currencyCode = "currency_code"
        case status
        case statusLabel = "status_label"
        case direction
        case mode
        case creatorId = "creator_id"
        case requesterId = "requester_id"
        case contentHidden = "content_hidden"
        case maskedFields = "masked_fields"
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case targetAmount = "target_amount"
        case targetAmountMinor = "target_amount_minor"
        case targetCurrencyCode = "target_currency_code"
        case legalizationRequested = "legalization_requested"
        case dueDate = "due_date"
        case overdue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedType = try container.decode(String.self, forKey: .type)
        type = decodedType
        let normalizedType = decodedType
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()
        id = try container.decode(Int.self, forKey: .id)
        pairId = try container.decodeIfPresent(Int.self, forKey: .pairId)
        // Lenient: a row without a timestamp costs itself its ordering hint, not
        // the whole page — `stableId` and the section headers already treat
        // `eventAt` as optional.
        eventAt = try container.decodeIfPresent(String.self, forKey: .eventAt)
        detailUrl = try container.decodeIfPresent(String.self, forKey: .detailUrl)
        // Cash-payment history entries currently have no title; the UI supplies a type-based fallback.
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        status = Self.decodeFlexibleIntIfPresent(from: container, forKey: .status)
        statusLabel = try container.decodeIfPresent(String.self, forKey: .statusLabel)
        direction = try container.decodeIfPresent(String.self, forKey: .direction)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        // Lenient on purpose, like every other enum here: a mode this build does
        // not know must cost the reader one direction line, not the whole row.
        mode = try? container.decodeIfPresent(DebtMode.self, forKey: .mode)
        creatorId = Self.decodeIdentityIfPresent(from: container, forKey: .creatorId)
        requesterId = Self.decodeIdentityIfPresent(from: container, forKey: .requesterId)
        let decodedMaskedFields = BlockedContentMasking.maskedFields(
            try? container.decodeIfPresent([String].self, forKey: .maskedFields)
        )
        maskedFields = decodedMaskedFields
        // `content_hidden` is derived from `masked_fields` when the server states
        // one — true iff something really was replaced — and read straight off the
        // payload otherwise, for a deployment older than §13.8.
        contentHidden = decodedMaskedFields.map { !$0.isEmpty }
            ?? Self.decodeFlexibleBoolIfPresent(from: container, forKey: .contentHidden)
            ?? false
        // Masked against whoever typed it, with the server's own answer for THIS
        // key as the second signal (handoff §13.8). An EMPTY title is left alone:
        // it carries no words to hide, and redacting it would replace the
        // type-word fallback the timeline draws for cash rows with a redaction
        // notice.
        //
        // This used to force `serverFlagged: false` on consolidation rows.
        // `content_hidden` folds two authors into one bool — requester
        // (title/period) OR reviewer (rejection_reason) — so a genuinely masked
        // `rejection_reason` flagged a row whose title belongs to the READER, and
        // the exception was the only way to stop the requester's own words being
        // hidden from them. `masked_fields` answers per key, so the exception is
        // gone and consolidation rows are trusted like every other type. §13.8
        // names this workaround by hand and says it "can come out".
        title = rawTitle.isEmpty
            ? rawTitle
            : (
                BlockedContentMasking.maskAuthored(
                    rawTitle,
                    authorId: creatorId ?? requesterId,
                    serverFlagged: BlockedContentMasking.isFieldMasked(
                        "title",
                        maskedFields: decodedMaskedFields,
                        // No `masked_fields` means an older server, and there the
                        // consolidation exception is still the right call.
                        serverFlagged: normalizedType == "obligation_consolidation"
                            ? false
                            : contentHidden
                    )
                ) ?? rawTitle
            )
        creditorId = Self.decodeIdentityIfPresent(from: container, forKey: .creditorId)
        debtorId = Self.decodeIdentityIfPresent(from: container, forKey: .debtorId)
        // `target_amount_minor` is already minor units; `target_amount` goes
        // through `Money::fromMinor()` like every other amount and arrives as a
        // major-unit decimal string. Same precedence the consolidation payload
        // model uses (ConsolidationProposal in Models/Obligation.swift).
        targetAmount = try Self.decodeFlexibleIntIfPresent(from: container, forKey: .targetAmountMinor)
            ?? container.decodeMinorUnitsIfPresent(forKey: .targetAmount)
        targetCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .targetCurrencyCode)
        )
        legalizationRequested = Self.decodeFlexibleBoolIfPresent(
            from: container,
            forKey: .legalizationRequested
        )
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        // Lenient like every other nested block here: a lateness payload this
        // build cannot read must cost the row one line, not the whole row.
        overdue = try? container.decodeIfPresent(OverdueMetadata.self, forKey: .overdue)
        borrowRequest = normalizedType == "borrow_request"
            ? try BorrowRequest(from: decoder)
            : nil
        cashPaymentRequest = normalizedType == "cash_payment_request"
            ? try CashPaymentRequest(from: decoder)
            : nil
    }

    private static func decodeFlexibleIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    /// A user id, or nil when the server had nobody to name. The history action
    /// casts every id with `(int)` and falls back to `?? 0` for `debtor_id`
    /// (GetPairHistoryAction.php:164), so 0 means "unknown", never user 0 — and
    /// comparing it against the reader's id would silently mislabel a row.
    private static func decodeIdentityIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        guard let value = decodeFlexibleIntIfPresent(from: container, forKey: key),
              value > 0 else {
            return nil
        }
        return value
    }

    private static func decodeFlexibleBoolIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Bool? {
        if let boolValue = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue != 0
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }
}
