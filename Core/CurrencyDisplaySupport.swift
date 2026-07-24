import Foundation

enum CurrencyDisplaySupport {
    static func codeSort(_ lhs: String, _ rhs: String) -> Bool {
        let lhsCode = MoneyCodec.normalizedCurrencyCode(lhs) ?? lhs.uppercased()
        let rhsCode = MoneyCodec.normalizedCurrencyCode(rhs) ?? rhs.uppercased()

        let lhsRank = rank(lhsCode)
        let rhsRank = rank(rhsCode)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }

        return lhsCode.localizedCaseInsensitiveCompare(rhsCode) == .orderedAscending
    }

    /// The home currency leads everywhere it appears. The app's hero balances
    /// are denominated in soʻm, so a picker or a balance list that puts USD
    /// first contradicts the surface the user just read.
    private static func rank(_ code: String) -> Int {
        switch code {
        case "UZS":
            return 0
        case "USD":
            return 1
        default:
            return 2
        }
    }
}
