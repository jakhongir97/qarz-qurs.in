import SwiftUI
// `ObligationOverduePresentation` carries a `Color`; the row presentation stores one.

struct ActivityViewDebugSeed {
    struct QuickPaySeed {
        let scope: ScopeContext
        let target: PayTarget
        let defaultAmount: Int?
        let defaultPayCurrencyCode: String?
        let defaultSourceCurrencyCode: String?
        let autoFocusAmountField: Bool

        init(
            scope: ScopeContext,
            target: PayTarget,
            defaultAmount: Int? = nil,
            defaultPayCurrencyCode: String? = nil,
            defaultSourceCurrencyCode: String? = nil,
            autoFocusAmountField: Bool = false
        ) {
            self.scope = scope
            self.target = target
            self.defaultAmount = defaultAmount
            self.defaultPayCurrencyCode = defaultPayCurrencyCode
            self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
            self.autoFocusAmountField = autoFocusAmountField
        }
    }

    let quickPay: QuickPaySeed?
    let isExporting: Bool
    let exportFileURL: URL?
    let currentUserId: Int?

    init(
        quickPay: QuickPaySeed? = nil,
        isExporting: Bool = false,
        exportFileURL: URL? = nil,
        currentUserId: Int? = nil
    ) {
        self.quickPay = quickPay
        self.isExporting = isExporting
        self.exportFileURL = exportFileURL
        self.currentUserId = currentUserId
    }
}

/// There is deliberately no `.settled` case. This feed is projected from
/// `/me/balances`, which returns only OPEN, not-fully-paid obligations and emits
/// no `status` key at all, so every projected row resolves to `.open`. A Settled
/// chip could therefore never match a row, never show a non-zero numeral and
/// never lead anywhere but a dead empty state. Do not re-add it unless the feed
/// starts carrying settled rows.
enum ActivityFilter: String, CaseIterable, Identifiable {
    case all
    case open

    var id: String { rawValue }

    /// "Total" named a sum where the control offers a filter. These are two
    /// equal options — All / Open — and the numeral above them is the only
    /// thing allowed to make a claim about size.
    var title: String {
        switch self {
        case .all:
            return "total".localized
        case .open:
            // Share the status key so the filter chip and the rows it selects
            // read the same word ("Unpaid").
            return "obligation_status_open".localized
        }
    }

    func includes(_ obligation: Obligation) -> Bool {
        switch self {
        case .all:
            return true
        case .open:
            return obligation.status == .open
        }
    }
}

struct ActivitySummaryCounts {
    var total = 0
    var open = 0
    /// Counts are computed over the pages already fetched. Until the last page
    /// is in, they are a floor, not a total — the chips say so rather than
    /// printing a number that grows as the reader scrolls.
    var isComplete = false
    /// Nothing has been fetched yet, so the ledger's size is simply unknown.
    /// A confident "0" here would read as a settled ledger, not as loading.
    var isUnknown = false

    static func make(
        from obligations: [Obligation],
        isComplete: Bool = true,
        isUnknown: Bool = false
    ) -> ActivitySummaryCounts {
        var counts = ActivitySummaryCounts()
        counts.isComplete = isComplete
        counts.isUnknown = isUnknown

        for obligation in obligations {
            counts.total += 1
            if obligation.status == .open {
                counts.open += 1
            }
        }

        return counts
    }

    /// The chip numeral: an em-dash while the size is unknown, an "at least"
    /// form while pages remain, the plain count once the ledger is whole.
    func displayText(for filter: ActivityFilter) -> String {
        if isUnknown { return "—" }

        let value: Int
        switch filter {
        case .all:
            value = total
        case .open:
            value = open
        }

        return isComplete ? "\(value)" : "\(value)+"
    }
}

/// Day-header copy for the timeline. Resolved where it is drawn rather than
/// where the page is fetched: switching the app language mid-session must not
/// leave English "Today" headers standing under Russian chrome. Dates outside
/// the current year carry their year, so a debt from last July cannot be read
/// as this one's.
enum ActivitySectionTitleSupport {
    static func title(for date: Date) -> String {
        if date == .distantPast { return "unknown_date".localized }

        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today".localized }
        if calendar.isDateInYesterday(date) { return "yesterday".localized }
        if !calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            return AppDateFormat.date(date)
        }
        return AppDateFormat.day(date)
    }
}

/// The moment after a cash handover is acknowledged. Held briefly so the
/// strongest action in the app resolves into something the reader can see —
/// a vanishing row is indistinguishable from a background refresh.
struct ActivitySettledCashConfirmation: Identifiable, Equatable {
    let id: Int
    let amountText: String?
    /// The same sum in the form VoiceOver reads as one number — see
    /// `ActivityCashAmountSpeech`. Nil exactly when `amountText` is.
    var spokenAmountText: String? = nil
    let counterpartyName: String?
    /// The part of the request the ledger could not apply, when the obligation
    /// shrank while the request was pending. Non-nil means this was **not** a
    /// full settlement and the headline must not claim it was.
    var shortfallText: String? = nil
    /// True when `confirmed_payment_id` came back null — the confirm succeeded
    /// but nothing at all could be applied.
    var appliedNothing: Bool = false

    var headline: String {
        if appliedNothing { return "cash_nothing_applied_title".localized }
        if shortfallText != nil { return "cash_partial_recorded_title".localized }
        return "cash_marked_settled".localized
    }
}

/// The spoken form of a cash request's amount.
///
/// `PayFlowComponentSupport.cashRequestAmountText` builds the *visible* string,
/// which pins ASCII-space grouping so one numeric style runs through the whole
/// app. VoiceOver reads "50 000" with a plain space as two separate numbers, so
/// every `accessibilityLabel` carrying a cash amount has to be built from the
/// locale-grouped form instead. This mirrors that helper's currency resolution
/// exactly, so the two can never name different money.
enum ActivityCashAmountSpeech {
    static func spokenAmountText(for request: CashPaymentRequest) -> String? {
        guard let amount = request.amount else { return nil }
        let currencyCode = MoneyCodec.normalizedCurrencyCode(request.currencyCode) ?? "UZS"
        return MoneyCodec.voiceOverAmountString(fromMinorUnits: amount, code: currencyCode)
    }
}

struct ActivityItemPresentation {
    let title: String
    let subtitle: String
    let detail: String?
    let progress: String?
    /// "Due: 12 Aug 2026", or nil when the item carries no agreed date. Same
    /// formatting as the balance list and the debt screen, so one obligation does
    /// not state its deadline two ways on two surfaces.
    var dueDateLabel: String?
    /// How late this item is, in the same words and the same pill the debt,
    /// expense and pay-picker screens use. Nil unless there is real lateness to
    /// report — see `overduePresentation(for:)`.
    var overdue: ObligationOverduePresentation?
    /// §5's balance honesty: the row's figure already reflects a recorded-but-
    /// unconfirmed cash receipt (`pending_receipt` off the wire, never local).
    var pendingReceiptBadge: String? = nil
}

/// The two strings on a balance row that name somebody, decided again at the
/// moment they are rendered or written to disk.
///
/// `MeBalanceItem` masks inside its `Decodable` initialiser
/// (`Models/MeBalanceItem.swift:192-242`), which is the right boundary — it is one
/// edit per model instead of one per `Text` — but it fixes the answer at FETCH
/// time. `ModerationStore.block()` writes `BlockedContentMasking.Registry` and
/// posts nothing; no screen in this tab refetches `/me/balances` on a block. So
/// every row already in memory keeps the name it was decoded with until the next
/// fetch. Re-asking the registry here costs a set lookup and can only ever add
/// masking, never remove it: `maskAuthoredName` is idempotent, and an
/// already-masked value contains no name to leak back.
///
/// Only fields whose subject is a specific, identified person go through this.
/// The title column does not, and must not — the row carries no author id, so the
/// only id available would be the counterparty's, and applying it would blank the
/// viewer's OWN titles on every row they share with a blocked person. See the
/// title slot in `makeCSV` below.
private enum ActivityBlockedTextSupport {
    /// The counterparty column/line.
    ///
    /// `counterparty.user_id` is the one id on the row that is a person by
    /// construction: wepay app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:189-199
    /// derives it from `creditor_id` or `debtor_id` per direction, so it is never
    /// the viewer and never a third party.
    static func counterpartyName(for item: MeBalanceItem) -> String? {
        BlockedContentMasking.maskAuthoredName(
            item.counterpartyFullName,
            authorId: item.counterpartyUserId
        )
    }

    /// The scope column/line.
    ///
    /// A PAIR scope's title *is* the counterparty's name server-side
    /// (`:219-222`), so it gets the same live re-check. A GROUP scope's title is
    /// the group's own and belongs to the owner, whom this payload does not name —
    /// `groupTitlesByScopeId` is how a caller that can reach the app's group cache
    /// supplies the already-redacted title; callers that cannot pass nothing and
    /// get the row's own string, which is what every balance surface shows today.
    static func scopeTitle(
        for item: MeBalanceItem,
        groupTitlesByScopeId: [Int: String] = [:]
    ) -> String? {
        switch item.scopeType {
        case .pair:
            return BlockedContentMasking.maskAuthoredName(
                item.scopeTitle,
                authorId: item.counterpartyUserId
            )
        case .group:
            guard let scopeId = item.scopeId,
                  let resolved = groupTitlesByScopeId[scopeId] else {
                return item.scopeTitle
            }
            return resolved
        case .none:
            return item.scopeTitle
        }
    }
}

enum ActivityItemPresentationSupport {
    static func make(
        obligation: Obligation,
        item: MeBalanceItem?
    ) -> ActivityItemPresentation {
        // An unknown source type (handoff §19.1) falls back to the generic
        // word; unknown parts simply drop out of the subtitle rather than
        // claiming a type or state the server never sent.
        let title = normalizedText(item?.sourceTitle)
            ?? normalizedText(item?.title)
            ?? obligation.sourceType?.title
            ?? "obligation_type_generic".localized
        // A middot separates metadata; a spaced hyphen reads as a minus sign
        // one glyph away from a money amount.
        let subtitle = [obligation.sourceType?.title, obligation.status?.title]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        return ActivityItemPresentation(
            title: title,
            subtitle: subtitle,
            detail: detailText(for: item),
            progress: progressText(for: item, fallbackCurrencyCode: obligation.currencyCode),
            dueDateLabel: dueDateLabel(for: item),
            overdue: overduePresentation(for: item, obligation: obligation),
            // Open rows only, the same guard the overdue pill applies. The wording
            // is `BalanceListRowSupport`'s so that one obligation does not describe
            // its unconfirmed receipt two different ways depending on which tab it
            // is read from.
            pendingReceiptBadge: (obligation.status == .open && item?.pendingReceipt == true)
                ? item.map(BalanceListRowSupport.pendingReceiptBadgeText(for:))
                : nil
        )
    }

    /// The raw `due_date` is never rendered: "2026-08-12" reads as machine output
    /// in all three languages. An unparseable string is dropped rather than shown
    /// raw — see `BalanceListRowSupport.dueDateLabel(for:)`, which this matches
    /// deliberately so the same row does not date itself two ways.
    private static func dueDateLabel(for item: MeBalanceItem?) -> String? {
        guard let date = DateParser.parse(item?.dueDate) else { return nil }
        return String(format: "due_date_value".localized, AppDateFormat.date(date))
    }

    /// Lateness worth acting on, or nil.
    ///
    /// Both narrowings are the balance list's, for the same reasons: an
    /// informational bucket ("Not overdue", "No due date agreed") stamped on every
    /// row buries the one item that is three months late, and the due-date line
    /// beside it already says everything an on-time item has to say; and a row
    /// whose status has moved past open must not wear a lateness pill it has
    /// already paid off, because this endpoint computes the bucket from the date
    /// alone and never learns that the obligation settled.
    private static func overduePresentation(
        for item: MeBalanceItem?,
        obligation: Obligation
    ) -> ObligationOverduePresentation? {
        guard obligation.status == .open else { return nil }
        guard let presentation = ObligationOverduePresentation.make(from: item?.overdue),
              presentation.severity != .informational else { return nil }
        return presentation
    }

    private static func detailText(for item: MeBalanceItem?) -> String? {
        guard let item else { return nil }

        // Both names come from `ActivityBlockedTextSupport`, not from the item
        // directly, so a block taken this session lands on the next render of this
        // row instead of on the next fetch. Masking before the de-duplication
        // below is deliberate: once a pair scope's title and the counterparty
        // resolve to the same placeholder they collapse to one part, rather than
        // printing "You owe Blocked user · in Blocked user".
        let counterpartyName = ActivityBlockedTextSupport.counterpartyName(for: item)
        var parts: [String] = []
        if let counterparty = normalizedText(counterpartyName) {
            switch item.balanceType {
            case .pay:
                parts.append(String(format: "activity_detail_you_owe".localized, counterparty))
            case .receive:
                parts.append(String(format: "activity_detail_owes_you".localized, counterparty))
            case .none:
                parts.append(String(format: "activity_detail_with".localized, counterparty))
            }
        }

        if let scopeTitle = normalizedText(ActivityBlockedTextSupport.scopeTitle(for: item)),
           scopeTitle != normalizedText(counterpartyName) {
            parts.append(String(format: "activity_detail_in_scope".localized, scopeTitle))
        }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "12 000 soʻm paid of 50 000 soʻm", or nil when nothing has been paid yet.
    ///
    /// The suppression used to read `paidAmount > 0 || item.status != .open`, which
    /// never suppressed anything: `/me/balances` emits no `status` key on its items
    /// (wepay app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:196-223),
    /// so `item.status` is always nil and `nil != .open` is always true — every
    /// untouched row carried a "0 soʻm paid of 50 000 soʻm" line restating what the
    /// amount already says. Dropping the status clause is not a behavioural
    /// regression for finished items either: the same query filters on
    /// `o.status = OPEN`, so this feed only ever returns open obligations and there
    /// is no settled row whose progress the clause could have been protecting.
    private static func progressText(
        for item: MeBalanceItem?,
        fallbackCurrencyCode: String?
    ) -> String? {
        guard let item,
              let paidAmount = item.paidAmount,
              let totalAmount = item.totalAmount,
              totalAmount > 0,
              paidAmount > 0 else {
            return nil
        }

        let currencyCode = item.displayCurrencyCode
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
            ?? "UZS"
        let paidText = MoneyCodec.currencyString(fromMinorUnits: paidAmount, code: currencyCode)
        let totalText = MoneyCodec.currencyString(fromMinorUnits: totalAmount, code: currencyCode)
        return String(format: "activity_detail_paid_of".localized, paidText, totalText)
    }

    private static func normalizedText(_ value: String?) -> String? {
        let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized?.isEmpty == false ? normalized : nil
    }
}

struct ActivityQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
    let payFlowDebugSeed: PayFlowDebugSeed?

    init(
        scope: ScopeContext,
        target: PayTarget,
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        payFlowDebugSeed: PayFlowDebugSeed? = nil
    ) {
        self.scope = scope
        self.target = target
        self.defaultAmount = defaultAmount
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
        self.payFlowDebugSeed = payFlowDebugSeed
    }

    init(seed: ActivityViewDebugSeed.QuickPaySeed) {
        self.init(
            scope: seed.scope,
            target: seed.target,
            defaultAmount: seed.defaultAmount,
            defaultPayCurrencyCode: seed.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: seed.defaultSourceCurrencyCode,
            payFlowDebugSeed: PayFlowDebugSeed(autoFocusAmountField: seed.autoFocusAmountField)
        )
    }
}

struct ActivityExportShareItem: Identifiable {
    let id = UUID()
    let fileURL: URL
}

/// How complete the pending-cash inbox can honestly claim to be.
enum ActivityCashRequestInboxAvailability {
    /// Only requests this device opened: `POST /pay` echoes back the ones it just
    /// created (`data.cash_payment_requests`), and that is the whole source.
    case localOnly
    /// A listing endpoint backs the inbox, so the card speaks for the account.
    case serverListed

    /// `.serverListed` since wepay `dev@6b42a6e` shipped the listing route.
    /// `routes/api.php:152-153` registers `GET /me/cash-payment-requests`, and
    /// `ListUserCashPaymentRequestsAction.php:26-39` returns every PENDING row
    /// where the caller is payer **or receiver** — the receiver's inbox, which
    /// no other endpoint provides. While this was pinned to `.localOnly` the
    /// only rows the app ever saw were the ones the payer's own device had just
    /// created, so a receiver had no account-wide way to find a confirmation
    /// waiting on them.
    static let current: ActivityCashRequestInboxAvailability = .serverListed

    /// The caveat a card with rows in it carries. Not an error and not a retry:
    /// nothing the reader can do makes the missing endpoint appear, but they can
    /// still act on the handover from the chat it belongs to.
    var limitationNotice: String? {
        switch self {
        case .localOnly:
            return "cash_request_inbox_session_only".localized
        case .serverListed:
            return nil
        }
    }

    /// What stands in for the card when there is nothing to list.
    ///
    /// The empty inbox is the normal case, not a failure and not a verdict: the
    /// receiver's device is never told a handover exists (only the payer's `POST
    /// /pay` response carries one), and even the payer's copy is session-scoped.
    /// So this must not say "nothing is pending" — that is a claim the app cannot
    /// support and, said to someone waiting on cash, is a lie with money behind
    /// it. It says what the list can show and where everything else lives.
    var emptyStateNotice: String? {
        switch self {
        case .localOnly:
            return "cash_request_inbox_empty_session_only".localized
        case .serverListed:
            return nil
        }
    }
}

/// The one place a pending cash payment request lives for the whole app.
///
/// `AppState` owns the adopted set: the tab badge counts the part of it awaiting
/// *this* user's confirmation, and the Activity inbox lists it. Two independent
/// caches drift the instant either one acts — a confirmed handover would leave
/// the card and keep its badge, which for an action whose entire purpose is
/// swearing that money changed hands is not a cosmetic defect. So every mutation
/// the inbox makes is written through this seam, and the inbox never holds a
/// request the store was not told about.
@MainActor
protocol CashPaymentRequestInboxStore: AnyObject {
    /// Replace with the server's complete pending snapshot. Unlike adoption, an
    /// empty snapshot must clear stale badges and outgoing rows.
    func replaceCashPaymentRequests(_ requests: [CashPaymentRequest])

    /// Insert-or-replace by id. Replacement is how a terminal status reaches the
    /// badge: the confirmed/cancelled/disputed row stays adopted, stops being
    /// `.pending`, and so drops out of the count without needing a delete API.
    func adoptCashPaymentRequests(_ requests: [CashPaymentRequest])
}

/// Declared here rather than in `AppState` so the store stays one type: AppState
/// already exposes exactly this method for the badge.
extension AppState: CashPaymentRequestInboxStore {}

/// The activity CSV is assembled on the device. There is no export endpoint:
/// dev @93c693a routes nothing under `/activity`, so `GET /activity/export.csv`
/// could only ever answer 404. Every column below already arrives with
/// `/me/balances`, so the file is written from the pages the tab has loaded
/// instead of being asked for a second time.
enum ActivityCSVExportSupport {
    /// Excel reads a BOM-less UTF-8 CSV as the legacy system codepage on both
    /// Windows and macOS, which turns Cyrillic counterparty names into mojibake.
    /// Three bytes, ignored by every other reader.
    private static let byteOrderMark = "\u{FEFF}"

    /// RFC 4180 specifies CRLF, and a lone LF is the one line ending Excel for
    /// Windows still folds into a single row.
    private static let lineSeparator = "\r\n"

    /// `truncatedAtRowCap` is the server's per-direction ceiling when the ledger hit
    /// it, and nil when the file holds everything.
    ///
    /// `groupTitlesByScopeId` is what the app calls each GROUP scope, keyed by
    /// `scope.id`. It exists because this file is held to a stricter standard than
    /// the screen it is made from. A row on screen is transient and one tap from
    /// the Groups tab, which already renders a blocked owner's group as
    /// "Group #12" (`Models/Group.swift:97-104`); a CSV is written to disk, handed
    /// to a share sheet, and read in a spreadsheet months later, where nothing
    /// corrects it. `/me/balances` sends no `owner_id`, so the balance row cannot
    /// make that call itself (`MeBalanceItem.groupScopeTitle`) — the caller
    /// resolves it from `GroupTitleCache` and passes it in. Empty map means the
    /// group cache is cold, and the row's own title is used: a file that omits the
    /// scope tells the reader less than one that names it.
    static func makeCSV(
        obligations: [Obligation],
        itemByObligationID: [Int: MeBalanceItem],
        truncatedAtRowCap: Int? = nil,
        groupTitlesByScopeId: [Int: String] = [:]
    ) -> String {
        var rows: [String] = [row(headerFields)]

        for obligation in obligations {
            let item = itemByObligationID[obligation.id]
            let presentation = ActivityItemPresentationSupport.make(
                obligation: obligation,
                item: item
            )
            let currencyCode = item?.displayCurrencyCode
                ?? MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)
                ?? "UZS"
            // Both re-decided against the live blocked set rather than taken off
            // the decoded row — see `ActivityBlockedTextSupport`. The ledger in
            // memory was decoded when its page was fetched, which for the case
            // that matters ("block them, then export") is before the block
            // existed. Hoisted out of the row literal below so the type checker
            // sees twelve plain `String`s.
            let counterpartyField: String = item
                .flatMap(ActivityBlockedTextSupport.counterpartyName(for:)) ?? ""
            let scopeField: String = item.flatMap {
                ActivityBlockedTextSupport.scopeTitle(
                    for: $0,
                    groupTitlesByScopeId: groupTitlesByScopeId
                )
            } ?? ""

            rows.append(
                row([
                    "\(obligation.id)",
                    // Was `obligation.createdAt`, under a column headed "Date".
                    // `/me/balances` sends no `created_at`, so that field is the
                    // projection's empty sentinel for every row — an entire column
                    // of nothing under a header that promises a fact. `due_date` is
                    // the one date these items genuinely carry, so the slot states
                    // it instead. Wire form on purpose, like the amounts below: a
                    // spreadsheet sorts an ISO date and cannot sort "12 Aug 2026".
                    item?.dueDate ?? "",
                    // An unknown type or status exports as an empty cell —
                    // a spreadsheet stating nothing beats one stating a guess.
                    obligation.sourceType?.title ?? "",
                    obligation.status?.title ?? "",
                    directionText(for: item),
                    counterpartyField,
                    scopeField,
                    // The title column is NOT re-checked, and that is the invariant
                    // rather than an omission. The row carries no author id —
                    // `ListCurrentUserBalanceItemsAction.php:225-252` selects
                    // `source_author_id` for its own masking (`:212-217`) and does
                    // not emit it — so the only id available to re-check against is
                    // the counterparty's, and using it would blank titles the
                    // VIEWER wrote on every row they share with a blocked person.
                    // The server has already masked this string against the true
                    // author, and the decode kept the sentinel out of it.
                    presentation.title,
                    // The wire already speaks major units with two decimals
                    // ("50000.00"); a spreadsheet column has to match it, not
                    // the screen's grouped-and-symbolled display form.
                    item?.totalAmount.map(MoneyCodec.decimalString(fromMinorUnits:))
                        ?? obligation.amount,
                    item?.paidAmount.map(MoneyCodec.decimalString(fromMinorUnits:)) ?? "",
                    item?.remainingAmount.map(MoneyCodec.decimalString(fromMinorUnits:)) ?? "",
                    currencyCode
                ])
            )
        }

        // `/me/balances` serves one capped page per direction, so a ledger that hit
        // the ceiling is short by whatever sits past it. The tab says so on screen;
        // a file called "your activity" that stops mid-ledger and writes nothing down
        // is the same quiet lie, only saved to disk. Trailing, so the header stays on
        // line 1 for every reader that expects it there.
        if let truncatedAtRowCap {
            rows.append(row([String(format: "activity_export_truncated_note".localized, truncatedAtRowCap)]))
        }

        return byteOrderMark + rows.joined(separator: lineSeparator) + lineSeparator
    }

    static func fileName(at date: Date) -> String {
        "activity-export-\(fileTimestampFormatter.string(from: date)).csv"
    }

    private static var headerFields: [String] {
        [
            "activity_export_column_id".localized,
            // Header and field move together: naming this column "Date" while it
            // carries the due date would shift the reader's whole understanding of
            // the file by one column.
            "label_due_date".localized,
            "activity_export_column_type".localized,
            "activity_export_column_status".localized,
            "activity_export_column_direction".localized,
            "activity_export_column_counterparty".localized,
            "activity_export_column_scope".localized,
            "activity_export_column_title".localized,
            "activity_export_column_amount".localized,
            "activity_export_column_paid".localized,
            "activity_export_column_remaining".localized,
            "activity_export_column_currency".localized
        ]
    }

    /// A blank direction would read as "neither", so an item the balance feed
    /// did not classify keeps an em-dash the way the summary chips do.
    private static func directionText(for item: MeBalanceItem?) -> String {
        switch item?.balanceType {
        case .pay:
            return "activity_export_direction_pay".localized
        case .receive:
            return "activity_export_direction_receive".localized
        case nil:
            return "—"
        }
    }

    private static func row(_ fields: [String]) -> String {
        fields.map(escaped).joined(separator: ",")
    }

    /// Two separate hazards in one place. RFC 4180 quoting keeps a comma or a
    /// newline inside a counterparty name from splitting the row; the leading
    /// apostrophe keeps a cell that begins `=`, `+`, `-`, `@` or a control
    /// character from being executed as a formula by Excel and Numbers. Both
    /// matter here because every name in this file was typed by someone else.
    static func escaped(_ field: String) -> String {
        var value = field
        if let first = value.first,
           "=+-@\t\r".contains(first) {
            value = "'" + value
        }

        guard value.contains(where: { ",\"\n\r".contains($0) }) else {
            return value
        }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static let fileTimestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()
}

enum ActivityQuickPaySupport {
    static func makeRequest(
        obligation: Obligation,
        item: MeBalanceItem?
    ) -> ActivityQuickPayRequest? {
        guard obligation.status == .open,
              let item,
              isPayDirection(item: item, obligation: obligation),
              let scope = scopeContext(from: item) else {
            return nil
        }

        guard let targetSourceType = item.quickPayResolvedSourceType else { return nil }
        guard let targetSourceId = item.sourceId ?? (obligation.sourceId > 0 ? obligation.sourceId : nil) else {
            return nil
        }

        let target = PayTarget(sourceType: targetSourceType, sourceId: targetSourceId)
        let defaultAmount = max(
            item.remainingAmount
                ?? item.amount
                ?? item.totalAmount
                ?? absoluteMinorUnits(from: obligation),
            0
        )
        let currencyCode = item.displayCurrencyCode
            ?? MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)

        return ActivityQuickPayRequest(
            scope: scope,
            target: target,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private static func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }

        switch scopeType {
        case .group:
            return .group(scopeId)
        case .pair:
            return .pair(scopeId)
        }
    }

    private static func isPayDirection(item: MeBalanceItem, obligation: Obligation) -> Bool {
        if let balanceType = item.balanceType {
            return balanceType == .pay
        }
        return signedMinorUnits(from: obligation) < 0
    }

    private static func signedMinorUnits(from obligation: Obligation) -> Int {
        if let minor = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return minor
        }
        // nil past the domain ceiling — see HomeView.amountMinorUnits.
        let doubleValue = Double(obligation.amount) ?? 0
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue)) ?? 0
    }

    private static func absoluteMinorUnits(from obligation: Obligation) -> Int {
        abs(signedMinorUnits(from: obligation))
    }
}
