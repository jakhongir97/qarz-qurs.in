import Foundation

enum ObligationProjectionSupport {
    struct ProjectionResult {
        let obligations: [Obligation]
        let itemLookup: [Int: MeBalanceItem]
    }

    /// Every `/me/balances` item carries its own `created_at` (§0.0.15: strict
    /// ISO-8601, UTC, never null, emitted with an explicit offset precisely so a
    /// strict decoder accepts it), and `MeBalanceItem` decodes it. So no date is
    /// injected here at all.
    ///
    /// This function used to take a `fallbackDate`, on the premise — written into
    /// this comment and now false — that the endpoint carried no `created_at` and
    /// the substitute was the only value these rows would ever render. The
    /// substitute has been dropped rather than re-pointed: with the real field on
    /// the wire, any row still arriving without one is a wire regression, and
    /// papering it over with a caller's timestamp would hide that behind a date
    /// that looks plausible. The "unknown date" tail downstream
    /// (`ActivitySectionTitleSupport.title(for:)` on `.distantPast`) stays as the
    /// defensive answer — it is reached by every obligation the Activity feed
    /// groups, not only by these projections.
    static func makeObligations(
        payItems: [MeBalanceItem],
        receiveItems: [MeBalanceItem]
    ) -> ProjectionResult {
        let payProjections = payItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .pay,
                fallbackId: index + 1
            )
            return (obligation: obligation, item: item)
        }

        let receiveProjections = receiveItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .receive,
                fallbackId: index + 100_000
            )
            return (obligation: obligation, item: item)
        }

        // Ordering used to be `sorted { $0.createdAt > $1.createdAt }` back when the
        // date was a single fabricated constant — every key identical, so the
        // comparator was false for every pair and the "Recent activity" section was
        // not ordered by recency at all. It degenerated to concatenation order: all
        // Pay rows, then all Receive rows, so a user with enough payables never saw
        // a single "owed to you" row on Home.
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
