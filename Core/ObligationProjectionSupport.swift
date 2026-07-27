import Foundation

enum ObligationProjectionSupport {
    struct ProjectionResult {
        let obligations: [Obligation]
        let itemLookup: [Int: MeBalanceItem]
    }

    /// `/me/balances` carries **no** `created_at` — its items are
    /// obligation_id/type/title/amount/currency_code/due_date/overdue/scope/source/
    /// counterparty/amounts and nothing else (ListCurrentUserBalanceItemsAction).
    /// So this fallback is not an occasional stand-in, it is the only value the UI
    /// ever renders for these rows.
    ///
    /// It used to be `Date()`, which stamped every projected obligation with the
    /// moment of the fetch: a debt from three months ago read "Today" on Home, and
    /// every Activity day-header said the same. An empty sentinel instead lets
    /// `DateParser.parse` return nil, which both readers already handle —
    /// `ActivitySectionTitleSupport.title(for:)` answers "unknown_date" for
    /// `.distantPast`, and Home now omits the caption rather than inventing one.
    static func makeObligations(
        payItems: [MeBalanceItem],
        receiveItems: [MeBalanceItem],
        fallbackDate: String = ""
    ) -> ProjectionResult {
        let fallbackDateString = fallbackDate

        let payProjections = payItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .pay,
                fallbackId: index + 1,
                fallbackDate: fallbackDateString
            )
            return (obligation: obligation, item: item)
        }

        let receiveProjections = receiveItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .receive,
                fallbackId: index + 100_000,
                fallbackDate: fallbackDateString
            )
            return (obligation: obligation, item: item)
        }

        // Ordering used to be `sorted { $0.createdAt > $1.createdAt }` over the
        // fabricated date above — every key identical, so the comparator was false
        // for every pair and the "Recent activity" section was not ordered by
        // recency at all. It degenerated to concatenation order: all Pay rows, then
        // all Receive rows, so a user with enough payables never saw a single
        // "owed to you" row on Home.
        //
        // The server already returns each direction newest-first (`orderByDesc('o.id')`),
        // so merging the two lists on obligation id descending restores real
        // recency without inventing a timestamp to sort on.
        //
        // The key is the RAW `obligation_id` off the item, deliberately not
        // `obligation.id`: `asObligation` adds 500_000_000 to every receive row to
        // keep the two directions from colliding in one id space, so sorting on the
        // projected id would put every receivable above every payable — the same
        // direction-blocked feed this is fixing, merely inverted. Rows with no
        // server id sort last, and the projected id breaks ties so the order is
        // deterministic rather than dependent on the sort's stability.
        let sorted = (payProjections + receiveProjections)
            .sorted { lhs, rhs in
                let lhsServerId = lhs.item.obligationId ?? 0
                let rhsServerId = rhs.item.obligationId ?? 0
                if lhsServerId != rhsServerId { return lhsServerId > rhsServerId }
                return lhs.obligation.id > rhs.obligation.id
            }

        var seenIds = Set<Int>()
        var obligations: [Obligation] = []
        var itemLookup: [Int: MeBalanceItem] = [:]
        for entry in sorted where seenIds.insert(entry.obligation.id).inserted {
            obligations.append(entry.obligation)
            itemLookup[entry.obligation.id] = entry.item
        }

        return ProjectionResult(
            obligations: obligations,
            itemLookup: itemLookup
        )
    }
}
