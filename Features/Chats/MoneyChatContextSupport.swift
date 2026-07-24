import Foundation

enum MoneyChatContextCopyStyle {
    case pair
    case group
}

struct MoneyChatContextSnapshot {
    let displayNetMinor: Int
    let title: String
    let subtitle: String
    let value: String
    let tone: MoneyChatContextTone
    let icon: String
}

enum MoneyChatContextSupport {
    static func tone(for netAmount: Int) -> MoneyChatContextTone {
        if netAmount > 0 { return .positive }
        if netAmount < 0 { return .caution }
        return .neutral
    }

    static func iconName(for netAmount: Int) -> String {
        // One received/sent diagonal app-wide: down-left = owed to you (in),
        // up-right = you owe (out) — the Wallet/banking convention the chat row
        // (ChatsBalancePolarity.systemImage) already uses. checkmark.seal.fill
        // is reserved for the "balance settled / nothing owed" state.
        if netAmount > 0 { return "arrow.down.left.circle.fill" }
        if netAmount < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }

    static func snapshot(
        copyStyle: MoneyChatContextCopyStyle,
        netAmount: Int,
        netByCurrency: [String: Int],
        summaryCurrencyCode: String?,
        openItemCount: Int
    ) -> MoneyChatContextSnapshot {
        let displayNetMinor = MoneyChatBalanceSupport.displayNetMinor(
            netAmount: netAmount,
            netByCurrency: netByCurrency
        )
        let tone = tone(for: displayNetMinor)
        let icon = iconName(for: displayNetMinor)
        let byCurrencySummary = MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: netByCurrency)

        return MoneyChatContextSnapshot(
            displayNetMinor: displayNetMinor,
            title: title(for: displayNetMinor, copyStyle: copyStyle),
            subtitle: subtitle(
                for: copyStyle,
                openItemCount: openItemCount,
                byCurrencySummary: byCurrencySummary
            ),
            value: value(
                for: displayNetMinor,
                summaryCurrencyCode: summaryCurrencyCode
            ),
            tone: tone,
            icon: icon
        )
    }

    private static func title(
        for displayNetMinor: Int,
        copyStyle: MoneyChatContextCopyStyle
    ) -> String {
        switch copyStyle {
        case .pair:
            // A dedicated amount-less key, not `you_are_owed` with its %@ torn
            // out: that left "You are owed " trailing a space in English and
            // "Sizga  qarz" — a hole mid-sentence — in Uzbek.
            if displayNetMinor > 0 { return "title_you_are_owed".localized }
            if displayNetMinor < 0 { return "you_need_to_pay".localized }
            return "you_are_settled".localized
        case .group:
            if displayNetMinor > 0 { return "label_group_owes_you".localized }
            if displayNetMinor < 0 { return "label_you_owe_group".localized }
            return "label_group_settled".localized
        }
    }

    private static func subtitle(
        for copyStyle: MoneyChatContextCopyStyle,
        openItemCount: Int,
        byCurrencySummary: String?
    ) -> String {
        switch copyStyle {
        case .pair:
            // The plural comes from Localizable.stringsdict, so Russian gets its
            // one/few/many forms. A hand-rolled `== 1` picked between two flat
            // strings and forced ru into the bureaucratic "Открытые записи: %d"
            // colon workaround.
            let openItemsText: String? = openItemCount > 0
                ? String(format: "open_items_count".localized, openItemCount)
                : nil

            if let byCurrencySummary {
                if let openItemsText {
                    return "\(openItemsText)\n\(byCurrencySummary)"
                }
                return byCurrencySummary
            }

            if let openItemsText {
                return openItemsText
            }

            return "chat_all_settled".localized
        case .group:
            // Same plural entry as the pair hero: one open-items vocabulary for
            // both thread types, and correct ru agreement instead of the
            // "Открытых позиций …: %d" colon workaround.
            if openItemCount > 0 {
                return String(format: "open_items_count".localized, openItemCount)
            }
            // One settled vocabulary for both thread types: the group hero used
            // to say "No pending actions right now" where the pair hero said
            // "Everything is settled", and the two drifted further in Uzbek.
            return "chat_all_settled".localized
        }
    }

    private static func value(
        for displayNetMinor: Int,
        summaryCurrencyCode: String?
    ) -> String {
        // Both thread types report a zero balance with the same word; `settled`
        // and `label_settled` had already drifted apart in Uzbek.
        if displayNetMinor == 0 {
            return "settled".localized
        }

        return MoneyCodec.currencyString(
            fromMinorUnits: abs(displayNetMinor),
            code: summaryCurrencyCode ?? "UZS"
        )
    }
}

enum MoneyChatContextMetricsSupport {
    static func netAmount(takes: Int, owes: Int) -> Int {
        max(takes, 0) - max(owes, 0)
    }

    static func netByCurrency(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int]
    ) -> [String: Int] {
        MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takesByCurrency,
            owesByCurrency: owesByCurrency
        )
    }

    static func summaryCurrencyCode(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int],
        fallbackCurrencyCode: String?,
        fallbackSourceCodes: [String?] = []
    ) -> String? {
        let allCodes = Array(owesByCurrency.keys) + Array(takesByCurrency.keys)
        if let byCurrencyCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: allCodes.map(Optional.some)) {
            return byCurrencyCode
        }

        if let fallbackSourceCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: fallbackSourceCodes) {
            return fallbackSourceCode
        }

        guard allCodes.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
    }

    static func openItemCount(openExpenses: Int, openDebts: Int, openBundles: Int = 0) -> Int {
        openExpenses + openDebts + openBundles
    }

    static func openExpenseCount(_ expenses: [Expense]) -> Int {
        expenses.filter { $0.status == .draft || $0.status == .finalized }.count
    }

    static func openDebtCount(_ debts: [Debt]) -> Int {
        debts.filter { $0.status == .draft || $0.status == .active }.count
    }

    static func openBundleCount(_ bundles: [ExpenseBundle]) -> Int {
        bundles.filter { $0.status != .settled }.count
    }
}
