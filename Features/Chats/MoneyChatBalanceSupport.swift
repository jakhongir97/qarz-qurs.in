import Foundation

enum MoneyChatBalanceSupport {
    static func netByCurrency(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int]
    ) -> [String: Int] {
        var net: [String: Int] = [:]
        for (code, amount) in takesByCurrency where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in owesByCurrency where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    static func displayNetMinor(
        netAmount: Int,
        netByCurrency: [String: Int]
    ) -> Int {
        if netByCurrency.count == 1, let single = netByCurrency.values.first {
            return single
        }
        return netAmount
    }

    static func uniqueCurrencyCode(from codes: [String?]) -> String? {
        let normalized = Set(codes.compactMap { MoneyCodec.normalizedCurrencyCode($0) })
        return normalized.count == 1 ? normalized.first : nil
    }

    static func byCurrencySummaryText(netByCurrency: [String: Int]) -> String? {
        guard !netByCurrency.isEmpty else { return nil }
        return netByCurrency
            .sorted { lhs, rhs in
                CurrencyDisplaySupport.codeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                let sign = amount > 0 ? "+" : "-"
                let text = MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
                return "\(sign)\(text)"
            }
            .joined(separator: " • ")
    }
}
