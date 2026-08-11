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
        // When the by-currency net collapses to a single code, `displayNetMinor`
        // IS that currency's net, so that code is the only correct label for the
        // hero — ahead of the caller's summary code, which states the
        // FX-converted total and can be a different currency entirely.
        let heroCurrencyCode = netByCurrency.count == 1
            ? (MoneyCodec.normalizedCurrencyCode(netByCurrency.keys.first) ?? summaryCurrencyCode)
            : summaryCurrencyCode
        let byCurrencySummary = subtitleByCurrencySummary(
            netByCurrency: netByCurrency,
            heroCurrencyCode: heroCurrencyCode,
            displayNetMinor: displayNetMinor
        )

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
                summaryCurrencyCode: heroCurrencyCode
            ),
            tone: tone,
            icon: icon
        )
    }

    /// The signed per-currency split rendered under the hero amount.
    ///
    /// It is suppressed only when it would restate the hero: a single currency
    /// whose code is the one the hero itself is labelled with. A map that nets
    /// down to one code while the hero resolves to a different code — or to none,
    /// and so falls back — keeps the line, because there it is the only correct
    /// statement of which currency the money is in.
    private static func subtitleByCurrencySummary(
        netByCurrency: [String: Int],
        heroCurrencyCode: String?,
        displayNetMinor: Int
    ) -> String? {
        if netByCurrency.count == 1,
           let onlyCode = netByCurrency.keys.first,
           let heroCode = MoneyCodec.normalizedCurrencyCode(heroCurrencyCode),
           MoneyCodec.normalizedCurrencyCode(onlyCode) == heroCode,
           // Only a line that RESTATES the hero may be dropped. If the single
           // currency's net and the hero figure disagree — the FX-converted total
           // netting to zero over a non-zero holding is the reachable case — this
           // line is the only thing on the card that would contradict a headline
           // reading "Everything is settled", so it has to stay.
           netByCurrency[onlyCode] == displayNetMinor {
            return nil
        }

        return MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: netByCurrency)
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
            //
            // The format string is loaded from the in-app language bundle, but
            // `String(format:)` without a locale picks the plural category from
            // the PROCESS locale — so a phone set to English showing the app in
            // Russian resolved count 3 against English rules and printed the
            // fraction-agreement form ("3 открытой позиции"). The in-app locale
            // has to be passed explicitly for the two halves to agree.
            let openItemsText: String? = openItemCount > 0
                ? String(
                    format: "open_items_count".localized,
                    locale: LocalizationManager.shared.locale,
                    openItemCount
                )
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
            // "Открытых позиций …: %d" colon workaround. Same locale argument as
            // the pair branch, for the same reason.
            if openItemCount > 0 {
                return String(
                    format: "open_items_count".localized,
                    locale: LocalizationManager.shared.locale,
                    openItemCount
                )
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

        // Past this point the by-currency map either is empty or holds more than
        // one code. When it holds more than one, the scalar the hero renders is
        // the FX-converted net, and `fallbackCurrencyCode` — the caller's
        // balances currency — is by definition the currency that net is stated
        // in, so it is the answer and the loaded items' own codes must not be
        // consulted: a thread holding two currencies but a single loaded item
        // would otherwise label the converted total with that item's code, which
        // is a wrong label rather than no label. Returning nil here left the hero
        // on its hardcoded "UZS" backstop.
        guard allCodes.isEmpty else {
            return MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
        }

        if let fallbackSourceCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: fallbackSourceCodes) {
            return fallbackSourceCode
        }

        return MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
    }

    static func openItemCount(
        openExpenses: Int,
        openDebts: Int,
        openBundles: Int = 0,
        openBorrowRequests: Int = 0
    ) -> Int {
        openExpenses + openDebts + openBundles + openBorrowRequests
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

    /// Cash loans that still have money outstanding.
    ///
    /// The same positive set the timeline branch uses
    /// (`PairChatView.isOpenHistoryItem`), for the same reason: this branch runs
    /// when `/pairs/{id}/history` has not answered, and the two must not report a
    /// different number for the same pair the moment one of them falls back.
    /// Listing the states positively — 1 PENDING · 4 AWAITING_BORROWER_RECEIPT ·
    /// 6 FUNDED · 9 DISPUTED · 10 EXPIRED_UNCONFIRMED (handoff §15.2, §11.7) —
    /// keeps a status this build has never seen from being counted as an unpaid
    /// obligation, and it is the inverse of
    /// `PairBorrowRequestStatusRules.terminalStatuses` (2/7/8/11).
    static func openBorrowRequestCount(_ borrowRequests: [BorrowRequest]) -> Int {
        borrowRequests.filter { PairBorrowRequestStatusRules.isOpen($0.status) }.count
    }
}
