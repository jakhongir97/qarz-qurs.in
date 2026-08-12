import Foundation

struct MeBalanceItem: Decodable, Hashable, Identifiable {
    let obligationId: Int?
    let balanceType: BalanceType?
    let title: String?
    let sourceTitle: String?
    let scopeType: ScopeType?
    let scopeId: Int?
    let scopeTitle: String?
    let counterpartyUserId: Int?
    let counterpartyFullName: String?
    let totalAmount: Int?
    let paidAmount: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?
    let amount: Int?
    let remainingAmount: Int?
    let currencyCode: String?
    let sourceCurrencyCode: String?
    let payCurrencyCode: String?
    let status: ObligationStatus?
    let createdAt: String?
    /// The obligation's own due date, carried on every balance item — the list
    /// query selects it per source type (wepay
    /// app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:141-146,203).
    let dueDate: String?
    /// The same bucket block `Debt`, `Expense` and `ExpenseBundle` already
    /// carry, emitted on every balance item as well
    /// (`OverdueBucket::fromDueDate`, wepay
    /// app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:204 and
    /// app/Domain/Obligations/Support/OverdueBucket.php:22-56). It was shipped
    /// on every row of this feed and read by nothing, so the one screen that
    /// exists to answer "which of these should I settle first?" could not say
    /// which of them was three months late.
    ///
    /// The block's English `label` is deliberately not modelled:
    /// `ObligationOverduePresentation` maps the `bucket` token to app copy so
    /// ru/uz readers never get "31-60 days overdue" in English.
    let overdue: OverdueMetadata?
    /// `content_hidden` (handoff §13.8): something on this row is a blocked
    /// user's words.
    ///
    /// `/me/balances` is called out by name in the handoff's masking table, and
    /// it is the one endpoint that masks WITHOUT stamping the flag today: wepay
    /// app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:201-216
    /// substitutes `BlockedContentPresenter::SENTINEL` into `counterparty.full_name`
    /// and runs `source_title` through `mask()`, but the item array it builds
    /// (`:224-251`) has no `content_hidden` key at all. So this reads as false on
    /// every live response and the sentinel branch of `BlockedContentMasking` is
    /// what actually fires.
    ///
    /// It is decoded anyway so that the day the server starts sending it is not a
    /// silent wire change — but it drives NO field on this row, and must not. A
    /// ROW flag cannot answer a PER-PERSON question ("is this counterparty
    /// blocked?") or a PER-AUTHOR one ("did a blocked user type this title?"), and
    /// on this endpoint those are three different people: see the counterparty
    /// branch in `init(from:)`. Every field here that can be hidden is already
    /// covered by a per-field signal — the server's own sentinel — so the flag
    /// buys nothing and costs a wrong redaction. Wiring it back in needs
    /// per-field attribution on the wire, not a second reading of this one bit.
    ///
    /// The totals are computed BEFORE masking server-side and are untouched here:
    /// a block hides words, never money.
    let contentHidden: Bool
    /// Backend §4's balance-honesty marker: this row's figure already reflects
    /// a recorded-but-unconfirmed cash receipt. Absent on every server that
    /// predates receipts, where it decodes nil and the row simply wears no
    /// provisional pill.
    let pendingReceipt: Bool?
    /// §0.0.19 behaviour 1: how much of this row's figure is the unconfirmed
    /// receipt. The headline totals have already dropped by exactly this amount,
    /// so printing it is what makes the two agree — without it the reader sees a
    /// reduced number and a wordless "pending" pill, with no way to tell how much
    /// of the drop is somebody's unagreed claim.
    ///
    /// Minor units, like every other amount on this row.
    let pendingReceiptMinor: Int?
    /// §11.2: present on archive rows (`state=settled`, backend §9.2) — but NOT on
    /// all of them, and nothing may be inferred from its absence. §0.0.6: a
    /// FORGIVEN obligation closes with `settled_at` still null, because no money
    /// moved, and §0.0.20 puts forgiven and voided obligations in this archive too
    /// (it answers "is this over?", not "how did it end?"). So this is a date to
    /// print when there is one, never a membership test.
    let settledAt: String?

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case balanceType = "type"
        case title
        case contentHidden = "content_hidden"
        case pendingReceipt = "pending_receipt"
        case settledAt = "settled_at"
        case source
        case scope
        case counterparty
        case amounts
        case sourceType = "source_type"
        case sourceId = "source_id"
        case amount
        case remainingAmount = "remaining_amount"
        case remaining
        case amountLeft = "amount_left"
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
        case scopeTypeRaw = "scope_type"
        case scopeIdRaw = "scope_id"
        case status
        case createdAt = "created_at"
        case dueDate = "due_date"
        case overdue
    }

    enum SourceKeys: String, CodingKey {
        case type, id, title
        case currencyCode = "currency_code"
    }

    enum ScopeKeys: String, CodingKey {
        case type, id, title
    }

    enum CounterpartyKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
    }

    enum AmountsKeys: String, CodingKey {
        case total
        case remaining
        case paid
        case pendingReceiptMinor = "pending_receipt_minor"
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
    }

    var id: String {
        if let obligationId {
            return "\(balanceType?.rawValue ?? "unknown")-\(obligationId)"
        }
        let typePart = sourceType.map { "\($0.rawValue)" } ?? "0"
        let sourcePart = sourceId.map { "\($0)" } ?? "0"
        return "\(balanceType?.rawValue ?? "unknown")-\(typePart)-\(sourcePart)-\(createdAt ?? "na")-\(amount ?? 0)-\(remainingAmount ?? 0)"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = Self.decodeIntIfPresent(from: container, forKey: .obligationId)
        balanceType = try container.decodeIfPresent(BalanceType.self, forKey: .balanceType)
        contentHidden = (try? container.decode(Bool.self, forKey: .contentHidden)) ?? false
        pendingReceipt = (try? container.decodeIfPresent(Bool.self, forKey: .pendingReceipt)) ?? nil
        settledAt = (try? container.decodeIfPresent(String.self, forKey: .settledAt)) ?? nil
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title)

        let sourceContainer = try? container.nestedContainer(keyedBy: SourceKeys.self, forKey: .source)
        let sourceCurrencyFromSourceContainer: String?
        let rawSourceTitle: String?
        if let sourceContainer {
            sourceType = MeBalanceItem.decodeSourceType(from: sourceContainer)
            sourceId = Self.decodeIntIfPresent(from: sourceContainer, forKey: .id)
            rawSourceTitle = try sourceContainer.decodeIfPresent(String.self, forKey: .title)
            sourceCurrencyFromSourceContainer = Self.decodeCurrencyCodeIfPresent(
                from: sourceContainer,
                forKey: .currencyCode
            )
        } else {
            // Lenient: an unknown source type costs the field, not the balance
            // row (handoff §19.1) — same rule as the nested-container branch.
            sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
            sourceId = Self.decodeIntIfPresent(from: container, forKey: .sourceId)
            rawSourceTitle = nil
            sourceCurrencyFromSourceContainer = nil
        }

        let scopeContainer = try? container.nestedContainer(keyedBy: ScopeKeys.self, forKey: .scope)
        let rawScopeTitle: String?
        if let scopeContainer {
            scopeType = MeBalanceItem.decodeScopeType(from: scopeContainer)
            scopeId = Self.decodeIntIfPresent(from: scopeContainer, forKey: .id)
            rawScopeTitle = try scopeContainer.decodeIfPresent(String.self, forKey: .title)
        } else {
            // Lenient for the same reason as `sourceType` above.
            scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeTypeRaw)
            scopeId = Self.decodeIntIfPresent(from: container, forKey: .scopeIdRaw)
            rawScopeTitle = nil
        }

        let counterpartyContainer = try? container.nestedContainer(keyedBy: CounterpartyKeys.self, forKey: .counterparty)
        let decodedCounterpartyUserId: Int?
        if let counterpartyContainer {
            decodedCounterpartyUserId = Self.decodeIntIfPresent(from: counterpartyContainer, forKey: .userId)
            counterpartyUserId = decodedCounterpartyUserId
            // `serverFlagged:` is deliberately NOT passed here, and that omission
            // is the whole point of this branch.
            //
            // `content_hidden` is a ROW flag — handoff §13.8 defines it as
            // "something on this row is a blocked user's words". This field is one
            // identified person's NAME. The two are the same question only in a
            // pair; in a group they come apart, and the server says so in its own
            // comment (wepay app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:201-206):
            // "the title is suppressed when whoever *authored* it is blocked,
            // which in a group is not necessarily the counterparty." So it tests
            // `isHiddenFor($userId, $counterpartyId)` for the name (`:207-210`)
            // and `mask($userId, $sourceAuthorId, …)` for the title (`:212-217`).
            //
            // So the natural server implementation of the flag — OR the two — turns
            // a group expense titled by blocked member B into a row whose
            // counterparty A, who is not blocked, renders as "Blocked user". The
            // viewer can no longer tell whom they owe, on the app's most-read
            // screen, because of somebody else's words.
            //
            // Nothing is lost by dropping it. Whenever the server considers this
            // person hidden it already substitutes `BlockedContentPresenter::SENTINEL`
            // into `counterparty.full_name` (`:207-210`), and `maskAuthoredName`
            // fires on that sentinel exactly as it fires on the local blocked set.
            // The per-field signal is on the wire; the row bit is not needed to
            // read it.
            counterpartyFullName = BlockedContentMasking.maskAuthoredName(
                try counterpartyContainer.decodeIfPresent(String.self, forKey: .fullName),
                authorId: decodedCounterpartyUserId
            )
        } else {
            decodedCounterpartyUserId = nil
            counterpartyUserId = nil
            counterpartyFullName = nil
        }

        // The three authored strings, masked last because they need the
        // counterparty's id.
        //
        // The server already substitutes the sentinel into all of them
        // (ListCurrentUserBalanceItemsAction.php:201-224), so the primary job
        // here is contract rule 13: `"[content_hidden_blocked]"` must never reach
        // a label, and this feed is the app's most-read screen — the home balance
        // list, its search index, the pay-target picker and the activity detail
        // line all read these strings.
        //
        // Titles here are masked by the SENTINEL ALONE — never by the local
        // blocked-id set — and that is the whole point.
        //
        // `ListCurrentUserBalanceItemsAction.php:210-217` masks `source_title`
        // against `source_author_id`, the true author, and its own comment says
        // why: "the title is suppressed when whoever *authored* it is blocked,
        // which in a group is not necessarily the counterparty." The row does
        // not carry that id, so the closest thing the client has is the
        // counterparty — and applying it here would blank titles the VIEWER
        // wrote, on every row they share with a blocked person. That is the
        // app's most-read screen turning into "Content from a blocked user"
        // against the user's own words.
        //
        // The server already got this exactly right; the client's job is only to
        // stop the sentinel reaching a label. This endpoint sends no
        // `content_hidden`, so the sentinel is the only signal — and it is
        // sufficient.
        title = BlockedContentMasking.maskAuthored(rawTitle, authorId: nil)
        sourceTitle = BlockedContentMasking.maskAuthored(rawSourceTitle, authorId: nil)
        // `scope.title` is the ONE field on this row that is the counterparty by
        // construction, and only in a PAIR scope (`:219-222` sets it to the
        // already-masked counterparty name). So the local set is legitimate here
        // and nowhere else on this row: it makes the block instant instead of
        // waiting a refetch. A GROUP scope's title belongs to the group, is
        // authored by nobody on this row, and the server never masks it —
        // blocking one member must not blank the whole group.
        scopeTitle = scopeType == .pair
            ? BlockedContentMasking.maskAuthoredName(
                rawScopeTitle,
                authorId: decodedCounterpartyUserId
            )
            : Self.groupScopeTitle(rawScopeTitle, scopeId: scopeId)

        let amountsContainer = try? container.nestedContainer(keyedBy: AmountsKeys.self, forKey: .amounts)
        let amountsCurrencyCode: String?
        let amountsSourceCurrencyCode: String?
        let amountsPayCurrencyCode: String?
        if let amountsContainer {
            totalAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .total)
            paidAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .paid)
            // `pending_receipt_minor` is a RAW minor-unit integer on the wire, unlike
            // every `Money::fromMinor()` sibling above it: ListCurrentUserBalanceItemsAction.php:328
            // emits `$reservedMinor` directly, the same minor figure it subtracts
            // from `remaining_minor` one line earlier. So it must NOT go through
            // `decodeMinorUnitsIfPresent`, which reads a bare Int as MAJOR units and
            // multiplies it by 100 — the badge printed 100x the reserved amount.
            // The helper stays as the fallback so a future string-shaped value is
            // still read instead of dropping the badge.
            if let rawPendingReceiptMinor = (try? amountsContainer.decodeIfPresent(Int.self, forKey: .pendingReceiptMinor)) ?? nil {
                pendingReceiptMinor = rawPendingReceiptMinor
            } else {
                pendingReceiptMinor = (try? amountsContainer.decodeMinorUnitsIfPresent(forKey: .pendingReceiptMinor)) ?? nil
            }
            remainingAmount =
                (try? amountsContainer.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .currencyCode)
            amountsSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .sourceCurrencyCode)
            amountsPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .payCurrencyCode)
        } else {
            totalAmount = nil
            paidAmount = nil
            pendingReceiptMinor = nil
            remainingAmount =
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = nil
            amountsSourceCurrencyCode = nil
            amountsPayCurrencyCode = nil
        }

        amount =
            (try? container.decodeMinorUnitsIfPresent(forKey: .amount)) ??
            totalAmount ??
            remainingAmount
        let topCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .currencyCode)
        let topSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .sourceCurrencyCode)
        let topPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .payCurrencyCode)
        currencyCode = amountsCurrencyCode
            ?? sourceCurrencyFromSourceContainer
            ?? topCurrencyCode
        sourceCurrencyCode = amountsSourceCurrencyCode
            ?? topSourceCurrencyCode
            ?? currencyCode
        payCurrencyCode = amountsPayCurrencyCode
            ?? topPayCurrencyCode
        // Lenient: an unknown status must cost the field, not empty the whole
        // pay-target picker (handoff §19.1).
        status = try? container.decodeIfPresent(ObligationStatus.self, forKey: .status)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        // Both stay non-throwing, like every other field on this item: a balance
        // feed that fails to decode empties the pay-target picker outright, and
        // a due date is never worth that.
        let decodedDueDate = (try? container.decodeIfPresent(String.self, forKey: .dueDate)) ?? nil
        // Distinct local names, never a rebind of the properties themselves:
        // shadowing a stored property in its own initializer is how a write ends
        // up going to a local constant instead of the model.
        let decodedOverdue = (try? container.decodeIfPresent(OverdueMetadata.self, forKey: .overdue)) ?? nil
        overdue = decodedOverdue
        // The block restates the date it was computed from
        // (`OverdueBucket::payload`, wepay
        // app/Domain/Obligations/Support/OverdueBucket.php:69), so it is the more
        // reliable of the two when the top-level column is absent.
        dueDate = decodedDueDate ?? decodedOverdue?.dueDate
    }

    /// A GROUP scope's title, with the one guard this row can honestly apply.
    ///
    /// `ListCurrentUserBalanceItemsAction.php:219-222` sets `scope.title` to
    /// `$row->group_title` verbatim for a group scope — it is the only authored
    /// string on the row that never passes through `BlockedContentPresenter`. The
    /// client cannot reproduce `AppGroup`'s check either: that one masks against
    /// `owner_id`, the group's author (`Models/Group.swift:64-83`), and this
    /// payload carries no owner. Substituting the counterparty would be actively
    /// wrong — blocking one member must not blank a group the two of you share
    /// with eight other people — so no local-set test happens here.
    ///
    /// What *was* missing is contract rule 13: this was the one masked field on
    /// the row with no sentinel guard at all, so the literal
    /// `[content_hidden_blocked]` would have reached a label the day the server
    /// starts masking group titles. The placeholder is `blockedGroupTitle(id:)`
    /// rather than the generic one so that a hidden group is named the same way on
    /// every surface — the Groups tab already renders it as "Group #12"
    /// (`Models/Group.swift:104`), and one screen saying that while the balance
    /// list says "Content from a blocked user" reads as two different things.
    ///
    /// `scopeId` is `scope.id`, an identifier, and forming a placeholder out of it
    /// changes no amount, date, status or id on this row.
    private static func groupScopeTitle(_ value: String?, scopeId: Int?) -> String? {
        guard BlockedContentMasking.isSentinel(value) else { return value }
        // Without an id there is nothing to number, so the generic placeholder is
        // the only honest answer left — never the raw sentinel.
        guard let scopeId else { return BlockedContentMasking.placeholder }
        return BlockedContentMasking.blockedGroupTitle(id: scopeId)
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

    private static func decodeCurrencyCodeIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> String? {
        if let rawValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return MoneyCodec.normalizedCurrencyCode(rawValue)
        }
        return nil
    }

    private static func decodeSourceType(from container: KeyedDecodingContainer<SourceKeys>) -> ObligationSourceType? {
        if let typed = try? container.decode(ObligationSourceType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ObligationSourceType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            if let asInt = Int(rawString), let mapped = ObligationSourceType(rawValue: asInt) {
                return mapped
            }
            switch rawString.lowercased() {
            case "debt":
                return .debt
            case "expense":
                return .expense
            case "expense_bundle", "bundle", "expensebundle":
                return .expenseBundle
            case "borrow_request", "borrowrequest":
                return .borrowRequest
            case "consolidation", "obligation_consolidation":
                return .consolidation
            default:
                return nil
            }
        }
        return nil
    }

    private static func decodeScopeType(from container: KeyedDecodingContainer<ScopeKeys>) -> ScopeType? {
        if let typed = try? container.decode(ScopeType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ScopeType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            switch rawString.lowercased() {
            case "group":
                return .group
            case "pair":
                return .pair
            default:
                return nil
            }
        }
        return nil
    }
}

extension MeBalanceItem {
    var displayCurrencyCode: String? {
        MoneyCodec.normalizedCurrencyCode(currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(payCurrencyCode)
    }

    var quickPayResolvedSourceType: ObligationSourceType? {
        // Financial routing must use the backend enum; titles are display text, not identifiers.
        sourceType
    }
}

extension MeBalanceItem {
    /// `fallbackDate` is the pre-§0.0.15 shim and defaults to nothing on purpose.
    /// Every `/me/balances` item now carries `created_at` — strict ISO-8601, UTC,
    /// never null — so substituting a caller-supplied date here would hide a real
    /// wire regression behind a plausible-looking timestamp. When the date is
    /// genuinely missing the row must say so: the empty string parses to nil, which
    /// `ActivitySectionTitleSupport` renders as "unknown date" rather than as
    /// today.
    func asObligation(direction: BalanceType, fallbackId: Int, fallbackDate: String = "") -> Obligation {
        let resolvedType = sourceType ?? .debt
        let resolvedSourceId = sourceId ?? fallbackId
        let rawAmount = remainingAmount ?? amount ?? 0
        let signedAmount = direction == .pay ? -abs(rawAmount) : abs(rawAmount)

        let obligationIdBase: Int
        if let backendObligationId = obligationId, backendObligationId > 0 {
            obligationIdBase = backendObligationId
        } else {
            let normalizedSourceId = max(resolvedSourceId, 0)
            let sourceBasedId = (resolvedType.rawValue * 1_000_000) + normalizedSourceId
            let normalizedFallbackId = max(fallbackId, 1)
            obligationIdBase = sourceBasedId + normalizedFallbackId
        }

        let obligationId = direction == .pay ? obligationIdBase : obligationIdBase + 500_000_000

        return Obligation(
            id: obligationId,
            sourceType: resolvedType,
            sourceId: resolvedSourceId,
            scopeId: nil,
            payerId: nil,
            recipientId: nil,
            amount: MoneyCodec.decimalString(fromMinorUnits: signedAmount),
            currencyCode: displayCurrencyCode,
            status: status ?? .open,
            createdAt: createdAt ?? fallbackDate
        )
    }
}
