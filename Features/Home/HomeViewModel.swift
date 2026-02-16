import Foundation
import SwiftUI

@MainActor
class HomeViewModel: ObservableObject {
    @Published var obligations: [Obligation] = []
    @Published var stats: HomeStats = HomeStats()

    struct HomeStats {
        var totalBalance: Int = 0
        var totalPay: Int = 0
        var totalReceive: Int = 0
        var payByCurrency: [String: Int] = [:]
        var receiveByCurrency: [String: Int] = [:]
        var overallByViewCurrency: [String: Int] = [:]

        var totalBalanceCurrencyCode: String {
            if overallByViewCurrency["UZS"] != nil {
                return "UZS"
            }
            return overallByViewCurrency.keys.sorted(by: Self.currencyCodeSort).first ?? "UZS"
        }

        var totalBalanceDisplayMinorUnits: Int {
            overallByViewCurrency[totalBalanceCurrencyCode] ?? totalBalance
        }

        var receiveSummaryText: String {
            Self.formatByCurrency(receiveByCurrency, fallbackAmount: totalReceive)
        }

        var paySummaryText: String {
            Self.formatByCurrency(payByCurrency, fallbackAmount: totalPay)
        }

        var netByCurrencySummaryText: String? {
            let merged = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            guard !merged.isEmpty else { return nil }

            let parts = merged
                .sorted { lhs, rhs in Self.currencyCodeSort(lhs.key, rhs.key) }
                .map { code, amount -> String in
                    let sign = amount > 0 ? "+" : "-"
                    let absoluteAmount = Swift.abs(amount)
                    let text = MoneyCodec.currencyString(fromMinorUnits: absoluteAmount, code: code)
                    return "\(sign)\(text)"
                }

            return parts.joined(separator: " • ")
        }

        var overallByViewSummaryText: String? {
            let primaryCode = totalBalanceCurrencyCode
            let extras = overallByViewCurrency
                .filter { code, amount in
                    code != primaryCode && amount != 0
                }
            guard !extras.isEmpty else { return nil }

            let parts = extras
                .sorted { lhs, rhs in Self.currencyCodeSort(lhs.key, rhs.key) }
                .map { code, amount in
                    "≈ \(MoneyCodec.currencyString(fromMinorUnits: amount, code: code))"
                }
            return parts.joined(separator: " • ")
        }

        private static func formatByCurrency(_ amounts: [String: Int], fallbackAmount: Int) -> String {
            let positive = amounts
                .filter { $0.value > 0 }

            if !positive.isEmpty {
                return positive
                    .sorted { lhs, rhs in currencyCodeSort(lhs.key, rhs.key) }
                    .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
                    .joined(separator: " + ")
            }

            return MoneyCodec.currencyString(fromMinorUnits: fallbackAmount)
        }

        private static func netByCurrency(receive: [String: Int], pay: [String: Int]) -> [String: Int] {
            var net: [String: Int] = [:]

            for (code, value) in receive where value != 0 {
                net[code, default: 0] += value
            }
            for (code, value) in pay where value != 0 {
                net[code, default: 0] -= value
            }

            return net.filter { $0.value != 0 }
        }

        private static func currencyCodeSort(_ lhs: String, _ rhs: String) -> Bool {
            func rank(_ code: String) -> Int {
                switch code {
                case "USD": return 0
                case "UZS": return 1
                default: return 2
                }
            }

            let lhsRank = rank(lhs)
            let rhsRank = rank(rhs)
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }
            return lhs < rhs
        }
    }

    func updateStats(currentUser: User?) {
        calculateStats(currentUser: currentUser)
        obligations = []
    }

    private func calculateStats(currentUser: User?) {
        let totalPay = max(currentUser?.currentPay ?? 0, 0)
        let totalReceive = max(currentUser?.currentReceive ?? 0, 0)

        let payByCurrency = (currentUser?.currentPayByCurrency ?? [:])
            .filter { $0.value > 0 }
        let receiveByCurrency = (currentUser?.currentReceiveByCurrency ?? [:])
            .filter { $0.value > 0 }
        let overallByViewCurrency = currentUser?.overallByViewCurrency ?? [:]

        stats = HomeStats(
            totalBalance: totalReceive - totalPay,
            totalPay: totalPay,
            totalReceive: totalReceive,
            payByCurrency: payByCurrency,
            receiveByCurrency: receiveByCurrency,
            overallByViewCurrency: overallByViewCurrency
        )
    }
}
