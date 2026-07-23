import SwiftUI

struct ChatListSummary {
    let text: String
    let color: Color
    let polarity: ChatsBalancePolarity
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
            return "checkmark.circle"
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
    let avatar: String
    let title: String
    let subtitle: String
    let subtitleColor: Color
    let typeLabel: String
    let typeIcon: String
    let typeColor: Color
    let balancePolarity: ChatsBalancePolarity
}

enum ChatsListSupport {
    static func makePairRowItem(
        _ pair: Pair,
        currentUserId: Int?,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatsConversationRowItem {
        let displayName = MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: currentUserId
        )
        let summary = pairSummary(for: pair, cachedBalance: cachedBalance)
        return ChatsConversationRowItem(
            id: "pair-\(pair.id)",
            destination: .pair(pair.id),
            avatar: MoneyChatFormatSupport.initials(from: displayName),
            title: displayName,
            subtitle: summary.text,
            subtitleColor: summary.color,
            typeLabel: "type_pair".localized,
            typeIcon: "person",
            typeColor: AppColors.pairAccent,
            balancePolarity: summary.polarity
        )
    }

    static func makeGroupRowItem(
        _ group: AppGroup,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatsConversationRowItem {
        let summary = groupSummary(for: group, cachedBalance: cachedBalance)
        // Archived groups must be distinguishable at a glance in the list.
        let isArchived = group.status == .archived
        return ChatsConversationRowItem(
            id: "group-\(group.id)",
            destination: .group(group.id),
            avatar: MoneyChatFormatSupport.initials(from: group.title),
            title: group.title,
            subtitle: summary.text,
            subtitleColor: summary.color,
            typeLabel: (isArchived ? "status_archived" : "type_group").localized,
            typeIcon: isArchived ? "archivebox" : "person.3",
            typeColor: isArchived ? AppColors.textSecondary : AppColors.groupAccent,
            balancePolarity: summary.polarity
        )
    }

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
            return ChatListSummary(
                text: String(
                    format: "you_get_format".localized,
                    formatMinorCurrency(net, currencyCode: currencyCode)
                ),
                color: AppColors.moneyPositive,
                polarity: .receivable
            )
        }
        if net < 0 {
            return ChatListSummary(
                text: String(
                    format: "you_owe".localized,
                    formatMinorCurrency(-net, currencyCode: currencyCode)
                ),
                color: AppColors.moneyNegative,
                polarity: .payable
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
            return ChatListSummary(text: "settled".localized, color: .secondary, polarity: .settled)
        }

        let positives = netByCurrency.filter { $0.value > 0 }
        let negatives = netByCurrency.filter { $0.value < 0 }

        if negatives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_get_format".localized, unsignedCurrencySummary(from: positives)),
                color: AppColors.moneyPositive,
                polarity: .receivable
            )
        }

        if positives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_owe".localized, unsignedCurrencySummary(from: negatives)),
                color: AppColors.moneyNegative,
                polarity: .payable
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

    private static func hasUnsettledCurrencyBalance(
        takes: [String: Int]?,
        owes: [String: Int]?
    ) -> Bool {
        let netByCurrency = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takes ?? [:],
            owesByCurrency: owes ?? [:]
        )
        return !netByCurrency.isEmpty
    }
}
