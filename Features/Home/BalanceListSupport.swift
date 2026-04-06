import Foundation

struct BalanceQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget?
    let allowTargetSelection: Bool
    let defaultAmount: Int?
    let defaultMode: PayMode
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?

    static func payAll(scope: ScopeContext) -> BalanceQuickPayRequest {
        BalanceQuickPayRequest(
            scope: scope,
            target: nil,
            allowTargetSelection: false,
            defaultAmount: nil,
            defaultMode: .all,
            defaultPayCurrencyCode: nil,
            defaultSourceCurrencyCode: nil
        )
    }
}

struct BalancePayAllScopeOption: Identifiable, Hashable {
    let scope: ScopeContext
    let title: String

    var id: String {
        "\(scope.scopeType.rawValue)-\(scope.id)"
    }
}

enum BalanceListSupport {
    static func summaryAmountText(
        type: BalanceType,
        totals: MeBalanceTotals,
        items: [MeBalanceItem]
    ) -> String {
        let nonZeroByCurrency = resolvedSummaryByCurrency(type: type, totals: totals, items: items)

        if !nonZeroByCurrency.isEmpty {
            let sortedAmounts = nonZeroByCurrency.sorted { lhs, rhs in
                if lhs.key == "USD" && rhs.key != "USD" { return true }
                if lhs.key != "USD" && rhs.key == "USD" { return false }
                return lhs.key < rhs.key
            }

            if sortedAmounts.count == 1,
               let single = sortedAmounts.first {
                return MoneyCodec.currencyString(fromMinorUnits: single.value, code: single.key)
            }

            return sortedAmounts
                .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
                .joined(separator: " + ")
        }

        return MoneyCodec.currencyString(
            fromMinorUnits: summaryAmount(type: type, totals: totals),
            code: summaryCurrencyCode(totals: totals)
        )
    }

    static func payAllScopeOptions(
        for type: BalanceType,
        items: [MeBalanceItem]
    ) -> [BalancePayAllScopeOption] {
        guard type == .pay else { return [] }

        var scopes: Set<ScopeContext> = []
        var titlesByScope: [ScopeContext: String] = [:]

        for item in items {
            guard isPayAllEligible(item),
                  let scope = scopeContext(from: item) else {
                continue
            }

            scopes.insert(scope)

            if titlesByScope[scope] == nil {
                titlesByScope[scope] = normalizedText(item.scopeTitle) ?? "\(scope.scopeType.title) #\(scope.id)"
            }
        }

        return scopes
            .map { scope in
                BalancePayAllScopeOption(
                    scope: scope,
                    title: titlesByScope[scope] ?? "\(scope.scopeType.title) #\(scope.id)"
                )
            }
            .sorted { lhs, rhs in
                lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
    }

    static func quickPayRequest(for item: MeBalanceItem) -> BalanceQuickPayRequest? {
        guard let scope = scopeContext(from: item),
              let sourceType = item.quickPayResolvedSourceType,
              let sourceId = item.sourceId else {
            return nil
        }

        if let status = item.status,
           status == .settled || status == .closed {
            return nil
        }

        let defaultAmount = outstandingAmount(for: item)

        return BalanceQuickPayRequest(
            scope: scope,
            target: PayTarget(sourceType: sourceType, sourceId: sourceId),
            allowTargetSelection: false,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultMode: .target,
            defaultPayCurrencyCode: item.displayCurrencyCode,
            defaultSourceCurrencyCode: item.displayCurrencyCode
        )
    }

    static func isPayAllEligible(_ item: MeBalanceItem) -> Bool {
        guard outstandingAmount(for: item) > 0 else { return false }

        if let status = item.status,
           status == .settled || status == .closed {
            return false
        }

        return item.scopeType != nil && item.scopeId != nil
    }

    static func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }
        return scopeType == .group ? .group(scopeId) : .pair(scopeId)
    }

    static func normalizedText(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func summaryAmount(type: BalanceType, totals: MeBalanceTotals) -> Int {
        type == .receive ? totals.receive : totals.pay
    }

    private static func summaryByCurrency(type: BalanceType, totals: MeBalanceTotals) -> [String: Int] {
        type == .receive ? totals.receiveByCurrency : totals.payByCurrency
    }

    private static func summaryByCurrencyFromItems(_ items: [MeBalanceItem]) -> [String: Int] {
        var aggregated: [String: Int] = [:]

        for item in items {
            guard let currencyCode = MoneyCodec.normalizedCurrencyCode(item.displayCurrencyCode) else {
                continue
            }

            let amount = outstandingAmount(for: item)
            guard amount > 0 else { continue }
            aggregated[currencyCode, default: 0] += amount
        }

        return aggregated
    }

    private static func resolvedSummaryByCurrency(
        type: BalanceType,
        totals: MeBalanceTotals,
        items: [MeBalanceItem]
    ) -> [String: Int] {
        let fromTotals = summaryByCurrency(type: type, totals: totals)
            .filter { $0.value > 0 }
        if !fromTotals.isEmpty {
            return fromTotals
        }
        return summaryByCurrencyFromItems(items)
            .filter { $0.value > 0 }
    }

    private static func summaryCurrencyCode(totals: MeBalanceTotals) -> String {
        MoneyCodec.normalizedCurrencyCode(totals.selectedCurrencyCode) ?? "UZS"
    }

    private static func outstandingAmount(for item: MeBalanceItem) -> Int {
        max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
    }
}
