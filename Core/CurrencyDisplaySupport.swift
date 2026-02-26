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

    private static func rank(_ code: String) -> Int {
        switch code {
        case "USD":
            return 0
        case "UZS":
            return 1
        default:
            return 2
        }
    }
}
