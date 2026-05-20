import SwiftUI

struct ChatListSummary {
    let text: String
    let color: Color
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
            typeColor: AppColors.pairAccent
        )
    }

    static func makeGroupRowItem(
        _ group: AppGroup,
        cachedBalance: (owes: Int, gets: Int)?
    ) -> ChatsConversationRowItem {
        let summary = groupSummary(for: group, cachedBalance: cachedBalance)
        return ChatsConversationRowItem(
            id: "group-\(group.id)",
            destination: .group(group.id),
            avatar: MoneyChatFormatSupport.initials(from: group.title),
            title: group.title,
            subtitle: summary.text,
            subtitleColor: summary.color,
            typeLabel: "type_group".localized,
            typeIcon: "person.3",
            typeColor: AppColors.groupAccent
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
            color: .secondary
        )
        guard let balance = pairBalance(for: pair, cachedBalance: cachedBalance) else { return fallback }
        return summaryFromBalance(balance)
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
            color: .secondary
        )
        guard let balance = groupBalance(for: group, cachedBalance: cachedBalance) else { return fallback }
        return summaryFromBalance(balance)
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

    private static func summaryFromBalance(_ balance: (owes: Int, gets: Int)) -> ChatListSummary {
        let net = balance.gets - balance.owes
        if net > 0 {
            return ChatListSummary(
                text: String(format: "you_get_format".localized, formatMinorCurrency(net)),
                color: AppColors.moneyPositive
            )
        }
        if net < 0 {
            return ChatListSummary(
                text: String(format: "you_owe".localized, formatMinorCurrency(-net)),
                color: AppColors.moneyNegative
            )
        }
        return ChatListSummary(text: "settled".localized, color: .secondary)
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
            return ChatListSummary(text: "settled".localized, color: .secondary)
        }

        let positives = netByCurrency.filter { $0.value > 0 }
        let negatives = netByCurrency.filter { $0.value < 0 }

        if negatives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_get_format".localized, unsignedCurrencySummary(from: positives)),
                color: AppColors.moneyPositive
            )
        }

        if positives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_owe".localized, unsignedCurrencySummary(from: negatives)),
                color: AppColors.moneyNegative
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
            color: AppColors.moneyNegative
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

    private static func formatMinorCurrency(_ minorAmount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: minorAmount)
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
