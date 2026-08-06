import SwiftUI

struct ChatListSummary {
    let text: String
    let color: Color
    let polarity: ChatsBalancePolarity
    // Split-out pieces for the trailing amount column: the bare amount and
    // the short direction word rendered beneath it. Nil when there is no
    // single-direction amount (settled, mixed, or no balance data).
    var amountText: String? = nil
    var directionText: String? = nil
}

enum ChatsBalancePolarity {
    case receivable
    case payable
    case mixed
    case settled

    var systemImage: String {
        switch self {
        case .receivable:
            return "arrow.down.left.circle.fill"
        case .payable:
            return "arrow.up.right.circle.fill"
        case .mixed:
            return "arrow.left.arrow.right.circle.fill"
        case .settled:
            // Balance-settled is a status/verification state, not a one-off
            // action success, so it wears the same seal the context-card hero
            // uses (checkmark.seal.fill) — one settled glyph across chat.
            return "checkmark.seal.fill"
        }
    }
}

struct ChatNavigationTarget: Identifiable, Hashable {
    let id: UUID
    let route: PushNotificationRoute
}

enum ChatsConversationDestination: Hashable {
    case pair(Int)
    case group(Int)
}

struct ChatsConversationRowItem: Identifiable {
    let id: String
    let destination: ChatsConversationDestination
    // No precomputed initials: the row renders through AppAvatar, which
    // derives them from `title` so every circle in the app matches.
    let title: String
    let subtitle: String
    let typeLabel: String
    let typeIcon: String
    let balancePolarity: ChatsBalancePolarity
    // Trailing cluster: relative last-activity date, right-aligned amount
    // with its direction word, and an unsettled-balance indicator dot.
    var timestampText: String? = nil
    // The sort key behind `timestampText`. The formatted string collapses
    // today/yesterday into words, so ordering has to read the real date. A row
    // may carry this without rendering a date (group rows do) — ordering is a
    // heuristic, whereas a rendered date is a claim.
    var lastActivityAt: Date? = nil
    var amountText: String? = nil
    var directionText: String? = nil
    var isUnsettled: Bool = false
    // Client-local "don't nudge me" flag for pair chats (groups have no local
    // mute). Drives the muted glyph and the Unmute/Mute menu label.
    var isMuted: Bool = false
    // The other member of a 1:1 thread; nil for groups, and nil for a pair whose
    // payload never named them. Carried on the row so the block state can be
    // re-derived from the live local set rather than frozen at fetch time.
    var counterpartyUserId: Int? = nil
    /// Blocked in either direction — the row moves to the collapsed Blocked
    /// section and is NEVER dropped. Handoff §13.8: "The row is NOT removed —
    /// otherwise an outstanding obligation would be unreachable and
    /// unsettleable."
    var isBlocked: Bool = false
}

enum ChatsListSupport {
    static func makePairRowItem(
        _ pair: Pair,
        currentUserId: Int?,
        cachedBalance: (owes: Int, gets: Int)?,
        isMuted: Bool = false
    ) -> ChatsConversationRowItem {
        let displayName = MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: currentUserId
        )
        let summary = pairSummary(for: pair, cachedBalance: cachedBalance)
        let lastActivity = pair.updatedAt ?? pair.createdAt
        // `displayName` is already masked upstream when the counterparty is
        // blocked (`ListPairsAction.php:72-74` sends the sentinel in
        // `other.full_name`, and the model layer maps it to the localized
        // placeholder), so nothing here re-masks it. This resolves the id and
        // the suppression flag only.
        let counterpartyUserId = BlockedPairSupport.counterpartyUserId(
            in: pair,
            currentUserId: currentUserId
        )
        return ChatsConversationRowItem(
            id: "pair-\(pair.id)",
            destination: .pair(pair.id),
            title: displayName,
            subtitle: rowSubtitle(for: summary),
            typeLabel: "type_pair".localized,
            typeIcon: "person",
            balancePolarity: summary.polarity,
            timestampText: rowTimestamp(lastActivity),
            lastActivityAt: MoneyChatFormatSupport.parseDate(lastActivity),
            amountText: summary.amountText,
            directionText: summary.directionText,
            isUnsettled: summary.polarity != .settled,
            isMuted: isMuted,
            counterpartyUserId: counterpartyUserId,
            // Two signals. The server's own flag survives a relaunch and covers
            // the case where the OTHER party did the blocking; the local set
            // makes the move to the Blocked section land on the frame of the
            // tap, before `/pairs` has been asked again.
            isBlocked: BlockedPairSupport.isSuppressed(
                serverFlag: pair.isBlocked,
                counterpartyUserId: counterpartyUserId
            )
        )
    }

    static func makeGroupRowItem(
        _ group: AppGroup,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatsConversationRowItem {
        let summary = groupSummary(for: group, cachedBalance: cachedBalance)
        // Archived groups must be distinguishable at a glance in the list. Only
        // the label and the glyph carry that: the row renders its type badge in a
        // fixed fill, so the tint this used to compute was written and never read.
        // GET /groups filters to active memberships on active groups anyway, so
        // this branch is defensive rather than a state seen in practice.
        let isArchived = group.status == .archived
        return ChatsConversationRowItem(
            id: "group-\(group.id)",
            destination: .group(group.id),
            title: group.title,
            subtitle: rowSubtitle(for: summary),
            typeLabel: (isArchived ? "status_archived" : "type_group").localized,
            typeIcon: isArchived ? "archivebox" : "person.3",
            balancePolarity: summary.polarity,
            // No trailing date for a group row. Nothing the app can read tells
            // it when money last moved in a group: `created_at` is the only
            // timestamp on the wire, `updated_at` is absent from GET /groups/{id}
            // and would only move when the group is renamed anyway. Rendering
            // the creation date in the column where a pair row renders its last
            // activity asserted a recency the client cannot know — a group that
            // was busy this morning read as untouched since May. The creation
            // date stays as the ordering key below, where it is a stable proxy
            // and never claims to be anything; it is not shown as a fact.
            timestampText: nil,
            lastActivityAt: MoneyChatFormatSupport.parseDate(group.createdAt),
            amountText: summary.amountText,
            directionText: summary.directionText,
            isUnsettled: summary.polarity != .settled
        )
    }

    /// Newest activity first; rows without a parsable date sink to the bottom
    /// and settle alphabetically so the order never flickers between renders.
    static func isMoreRecent(
        _ lhs: ChatsConversationRowItem,
        _ rhs: ChatsConversationRowItem
    ) -> Bool {
        switch (lhs.lastActivityAt, rhs.lastActivityAt) {
        case let (left?, right?) where left != right:
            return left > right
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    // When the amount moves to the trailing column, the subtitle carries the
    // status instead of repeating the balance sentence; mixed and settled
    // summaries keep their full sentence because they have no single amount.
    private static func rowSubtitle(for summary: ChatListSummary) -> String {
        summary.amountText == nil ? summary.text : "chat_status_unsettled".localized
    }

    // The list's trailing column is one narrow line, so it keeps the bare
    // relative word; the clock time belongs in the thread, where several
    // items can share a day and need ordering.
    private static func rowTimestamp(_ isoString: String?) -> String? {
        MoneyChatFormatSupport.timeLabel(
            isoString,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday",
            includesTimeOfDay: false
        )
    }

    /// Conversations carrying a non-zero balance in EITHER direction — money the
    /// user owes and money the user is owed both count. It is a glance count of
    /// open books, the same thing the row's unsettled dot marks, and not a count
    /// of things waiting on the user: for the daftar user most of these are
    /// receivables they can take no action on, so it is not clearable by design.
    /// Anything that needs an actionable figure wants
    /// `pendingCashPaymentRequestCount` instead.
    ///
    /// Blocked pairs are deliberately still counted. A block hides words, never
    /// money (handoff §13.8): the obligation is open, it is still settleable from
    /// the thread the Blocked section keeps reachable, and dropping it from the
    /// badge would be the app quietly telling the user they owe less than they do.
    static func unsettledChatCount(
        pairs: [Pair],
        groups: [AppGroup],
        pairBalances: [Int: (owes: Int, gets: Int)],
        groupBalances: [Int: (owes: Int, gets: Int)]
    ) -> Int {
        let unsettledPairs = pairs.filter { pair in
            if hasUnsettledCurrencyBalance(
                takes: pair.currentUserTakesByCurrency,
                owes: pair.currentUserOwesByCurrency
            ) {
                return true
            }
            guard let balance = pairBalance(for: pair, cachedBalance: pairBalances[pair.id]) else { return false }
            return balance.owes != balance.gets
        }.count

        let unsettledGroups = groups.filter { group in
            if hasUnsettledCurrencyBalance(
                takes: group.currentUserTakesByCurrency,
                owes: group.currentUserOwesByCurrency
            ) {
                return true
            }
            guard let balance = groupBalance(for: group, cachedBalance: groupBalances[group.id]) else { return false }
            return balance.owes != balance.gets
        }.count

        return unsettledPairs + unsettledGroups
    }

    private static func pairSummary(
        for pair: Pair,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatListSummary {
        if let summaryByCurrency = summaryByCurrency(
            takes: pair.currentUserTakesByCurrency,
            owes: pair.currentUserOwesByCurrency
        ) {
            return summaryByCurrency
        }

        let fallback = ChatListSummary(
            text: "chat_default_description".localized,
            color: .secondary,
            polarity: .settled
        )
        guard let balance = pairBalance(for: pair, cachedBalance: cachedBalance) else { return fallback }
        return summaryFromBalance(
            balance,
            currencyCode: pair.currentUserObligations?.currencyCode
        )
    }

    private static func groupSummary(
        for group: AppGroup,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatListSummary {
        if let summaryByCurrency = summaryByCurrency(
            takes: group.currentUserTakesByCurrency,
            owes: group.currentUserOwesByCurrency
        ) {
            return summaryByCurrency
        }

        let fallback = ChatListSummary(
            text: group.description ?? "chat_default_description".localized,
            color: .secondary,
            polarity: .settled
        )
        guard let balance = groupBalance(for: group, cachedBalance: cachedBalance) else { return fallback }
        return summaryFromBalance(
            balance,
            currencyCode: group.currentUserObligations?.currencyCode
        )
    }

    private static func pairBalance(
        for pair: Pair,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> (owes: Int, gets: Int)? {
        if let cachedBalance {
            return cachedBalance
        }
        return makeBalance(owes: pair.currentUserOwesSum, gets: pair.currentUserTakesSum)
    }

    private static func groupBalance(
        for group: AppGroup,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> (owes: Int, gets: Int)? {
        if let cachedBalance {
            return cachedBalance
        }
        return makeBalance(
            owes: group.currentUserOwesSum ?? group.currentUserObligations?.owes,
            gets: group.currentUserTakesSum ?? group.currentUserObligations?.takes
        )
    }

    private static func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }

    private static func summaryFromBalance(
        _ balance: (owes: Int, gets: Int),
        currencyCode: String?
    ) -> ChatListSummary {
        let net = balance.gets - balance.owes
        if net > 0 {
            let amount = formatMinorCurrency(net, currencyCode: currencyCode)
            return ChatListSummary(
                text: String(format: "you_get_format".localized, amount),
                color: AppColors.moneyPositive,
                polarity: .receivable,
                amountText: amount,
                directionText: "label_you_get".localized
            )
        }
        if net < 0 {
            let amount = formatMinorCurrency(-net, currencyCode: currencyCode)
            return ChatListSummary(
                text: String(format: "you_owe".localized, amount),
                color: AppColors.moneyNegative,
                polarity: .payable,
                amountText: amount,
                directionText: "label_you_owe".localized
            )
        }
        return ChatListSummary(text: "settled".localized, color: .secondary, polarity: .settled)
    }

    private static func summaryByCurrency(
        takes: [String: Int]?,
        owes: [String: Int]?
    ) -> ChatListSummary? {
        let takes = takes ?? [:]
        let owes = owes ?? [:]
        guard !takes.isEmpty || !owes.isEmpty else { return nil }

        let netByCurrency = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takes,
            owesByCurrency: owes
        )
        guard !netByCurrency.isEmpty else {
            // The net being zero is not the same as nothing being owed. When both
            // gross sides carry money they cancelled arithmetically, and printing
            // "Settled" (uz "Toʻlangan" = *Paid*) over two open, unpaid
            // obligations is a false claim about money. Show both sides instead;
            // "Settled" is reserved for both gross sides being empty.
            let grossTakes = takes.filter { $0.value != 0 }
            let grossOwes = owes.filter { $0.value != 0 }
            if !grossTakes.isEmpty, !grossOwes.isEmpty {
                let oweText = String(
                    format: "you_owe".localized,
                    unsignedCurrencySummary(from: grossOwes)
                )
                let getText = String(
                    format: "you_get_format".localized,
                    unsignedCurrencySummary(from: grossTakes)
                )
                return ChatListSummary(
                    text: "\(oweText) • \(getText)",
                    color: AppColors.moneyNegative,
                    polarity: .mixed
                )
            }
            return ChatListSummary(text: "settled".localized, color: .secondary, polarity: .settled)
        }

        let positives = netByCurrency.filter { $0.value > 0 }
        let negatives = netByCurrency.filter { $0.value < 0 }

        if negatives.isEmpty {
            let amount = unsignedCurrencySummary(from: positives)
            return ChatListSummary(
                text: String(format: "you_get_format".localized, amount),
                color: AppColors.moneyPositive,
                polarity: .receivable,
                amountText: amount,
                directionText: "label_you_get".localized
            )
        }

        if positives.isEmpty {
            let amount = unsignedCurrencySummary(from: negatives)
            return ChatListSummary(
                text: String(format: "you_owe".localized, amount),
                color: AppColors.moneyNegative,
                polarity: .payable,
                amountText: amount,
                directionText: "label_you_owe".localized
            )
        }

        let oweText = String(
            format: "you_owe".localized,
            unsignedCurrencySummary(from: negatives)
        )
        let getText = String(
            format: "you_get_format".localized,
            unsignedCurrencySummary(from: positives)
        )

        return ChatListSummary(
            text: "\(oweText) • \(getText)",
            color: AppColors.moneyNegative,
            polarity: .mixed
        )
    }

    private static func unsignedCurrencySummary(from amountsByCurrency: [String: Int]) -> String {
        amountsByCurrency
            .sorted { lhs, rhs in
                CurrencyDisplaySupport.codeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
            }
            .joined(separator: " + ")
    }

    private static func formatMinorCurrency(_ minorAmount: Int, currencyCode: String?) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: minorAmount,
            code: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
        )
    }

    /// Unsettled means "money is still owed in at least one direction", NOT
    /// "the arithmetic net is non-zero".
    ///
    /// `netByCurrency` filters out currencies that cancel exactly, so a
    /// conversation where you owe 100 USD and are owed 100 USD netted to nothing
    /// and dropped out of the tab badge — while both obligations were still open
    /// and unpaid. Two open debts are two open debts; only the gross sides being
    /// zero means settled.
    private static func hasUnsettledCurrencyBalance(
        takes: [String: Int]?,
        owes: [String: Int]?
    ) -> Bool {
        let hasGrossTakes = (takes ?? [:]).contains { $0.value != 0 }
        let hasGrossOwes = (owes ?? [:]).contains { $0.value != 0 }
        return hasGrossTakes || hasGrossOwes
    }
}
