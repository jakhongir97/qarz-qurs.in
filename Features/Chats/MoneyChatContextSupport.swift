import Foundation

enum MoneyChatContextSupport {
    static func tone(for netAmount: Int) -> MoneyChatContextTone {
        if netAmount > 0 { return .positive }
        if netAmount < 0 { return .caution }
        return .neutral
    }

    static func iconName(for netAmount: Int) -> String {
        if netAmount > 0 { return "arrow.down.right.circle.fill" }
        if netAmount < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }
}

enum MoneyChatContextMetricsSupport {
    static func netAmount(takes: Int, owes: Int) -> Int {
        max(takes, 0) - max(owes, 0)
    }

    static func summaryCurrencyCode(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int],
        fallbackCurrencyCode: String?
    ) -> String? {
        let allCodes = Array(owesByCurrency.keys) + Array(takesByCurrency.keys)
        if let byCurrencyCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: allCodes.map(Optional.some)) {
            return byCurrencyCode
        }

        guard allCodes.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
    }

    static func openItemCount(openExpenses: Int, openDebts: Int, openBundles: Int = 0) -> Int {
        openExpenses + openDebts + openBundles
    }
}
