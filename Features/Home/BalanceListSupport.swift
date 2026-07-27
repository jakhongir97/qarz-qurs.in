import Foundation
import SwiftUI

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

/// Client-side ordering for the balance list. The `/me/balances` endpoint has no page
/// cursor and no text-search or sort parameters, so the client asks for the contract
/// maximum in one shot and reorders and filters on-device. Note the cap is real: past
/// `APIEndpoints.meBalancesMaxLimit` rows the set below is incomplete, which is why
/// `BalanceListTruncationNote` exists.
enum BalanceSortOption: String, CaseIterable, Identifiable {
    /// Newest first — the order the view model already produces.
    case recent
    case oldest
    /// Largest outstanding amount first.
    case amount
    /// Counterparty name, A→Z — the "who" dimension within a single direction.
    case name

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return "balance_sort_recent".localized
        case .oldest: return "balance_sort_oldest".localized
        case .amount: return "balance_sort_amount".localized
        case .name: return "balance_sort_name".localized
        }
    }

    var systemImage: String {
        switch self {
        case .recent: return "clock"
        case .oldest: return "clock.arrow.circlepath"
        case .amount: return "arrow.up.arrow.down"
        case .name: return "textformat"
        }
    }
}

enum BalanceListSupport {
    /// One formatted line per currency. The card stacks them at full size; joining
    /// them into a single "A + B" string is what used to make a two-currency hero
    /// render smaller than a one-currency one.
    static func summaryAmountLines(
        type: BalanceType,
        totals: MeBalanceTotals,
        items: [MeBalanceItem]
    ) -> [String] {
        let nonZeroByCurrency = resolvedSummaryByCurrency(type: type, totals: totals, items: items)

        if !nonZeroByCurrency.isEmpty {
            return nonZeroByCurrency
                .sorted { lhs, rhs in
                    if lhs.key == "USD" && rhs.key != "USD" { return true }
                    if lhs.key != "USD" && rhs.key == "USD" { return false }
                    return lhs.key < rhs.key
                }
                .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
        }

        return [
            MoneyCodec.currencyString(
                fromMinorUnits: summaryAmount(type: type, totals: totals),
                code: summaryCurrencyCode(totals: totals)
            )
        ]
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
                titlesByScope[scope] = normalizedText(item.scopeTitle) ?? scope.scopeType.title
            }
        }

        return scopes
            .map { scope in
                BalancePayAllScopeOption(
                    scope: scope,
                    title: titlesByScope[scope] ?? scope.scopeType.title
                )
            }
            .sorted { lhs, rhs in
                lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
    }

    /// Filter by the free-text query, then order by the chosen sort. Both run over the
    /// already-loaded page set (see `BalanceSortOption`).
    static func displayItems(
        _ items: [MeBalanceItem],
        searchText: String,
        sort: BalanceSortOption
    ) -> [MeBalanceItem] {
        sorted(filtered(items, searchText: searchText), by: sort)
    }

    static func filtered(_ items: [MeBalanceItem], searchText: String) -> [MeBalanceItem] {
        guard let query = normalizedText(searchText) else { return items }
        return items.filter { matches($0, query: query) }
    }

    static func sorted(_ items: [MeBalanceItem], by sort: BalanceSortOption) -> [MeBalanceItem] {
        switch sort {
        case .recent:
            // The view model already emits newest-first; keep it stable.
            return items
        case .oldest:
            return items.sorted { lhs, rhs in
                switch (DateParser.parse(lhs.createdAt), DateParser.parse(rhs.createdAt)) {
                case let (.some(left), .some(right)): return left < right
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): return false
                }
            }
        case .amount:
            return items.sorted { outstandingAmount(for: $0) > outstandingAmount(for: $1) }
        case .name:
            return items.sorted { lhs, rhs in
                sortableName(lhs).localizedCaseInsensitiveCompare(sortableName(rhs)) == .orderedAscending
            }
        }
    }

    private static func matches(_ item: MeBalanceItem, query: String) -> Bool {
        let fields = [item.counterpartyFullName, item.title, item.sourceTitle, item.scopeTitle]
        return fields.contains { field in
            guard let field = normalizedText(field) else { return false }
            return field.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private static func sortableName(_ item: MeBalanceItem) -> String {
        normalizedText(item.counterpartyFullName)
            ?? normalizedText(item.scopeTitle)
            ?? normalizedText(item.title)
            ?? ""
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

    /// Home's bento tile and hero read `global_balances_by_currency` — the uncapped
    /// figure from the totals table — while this card used to read the type-scoped
    /// `balances_by_currency`, which the backend sums over the same 100/200 rows it
    /// just capped. Two screens one tap apart therefore quoted different amounts for
    /// the same money. This is purely a source swap: each row already carries its own
    /// `pay`/`receive` in its own currency and is read for this screen's direction
    /// only — minor units are never added across currencies.
    private static func summaryByCurrency(type: BalanceType, totals: MeBalanceTotals) -> [String: Int] {
        var fromGlobalRows: [String: Int] = [:]
        for row in totals.globalBalancesByCurrency {
            guard let code = row.currencyCode else { continue }
            fromGlobalRows[code] = type == .receive ? row.receive : row.pay
        }
        if fromGlobalRows.values.contains(where: { $0 > 0 }) {
            return fromGlobalRows
        }

        return type == .receive ? totals.receiveByCurrency : totals.payByCurrency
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

/// Says out loud what `/me/balances` never will: the list stops at its cap. Without
/// it the rows simply end, and a search for the 210th debtor in a to'yona ledger
/// answers "No matches" — a false statement about the reader's own data. The copy
/// deliberately claims only "the first N": the response's `items_count` is the size
/// of the capped page, so the client has no honest way to say "N of M".
struct BalanceListTruncationNote: View {
    let limit: Int

    var body: some View {
        Text(String(format: "balance_list_truncated_note".localized, limit))
            .font(.footnote)
            .foregroundStyle(AppColors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
    }
}
