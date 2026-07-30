import Foundation

struct MoneyChatTargetedPayDefaults {
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct MoneyChatTargetedPayRequest: Identifiable {
    let id = UUID()
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

enum MoneyChatBundleSupport {
    /// The item count, or an explicit unknown.
    ///
    /// These rows are built straight from the bundle LIST payload, and
    /// ListGroupExpenseBundlesAction.php emits neither `summary` nor `expenses` —
    /// only GET bundle carries `summary.expenses_count`. Folding the absent count
    /// to 0 therefore printed a confident "0 items" on every bundle in the thread,
    /// including full ones.
    static func amountText(_ bundle: ExpenseBundle) -> String {
        guard let count = bundle.summary?.expensesCount ?? bundle.expenses?.count else {
            return "meta_items_count_unknown".localized
        }
        return String(format: "meta_items_count".localized, count)
    }

    static func meta(_ bundle: ExpenseBundle, currentUserId: Int?) -> String? {
        var parts: [String] = []

        if let summary = bundle.summary {
            parts.append(
                String(
                    format: "meta_planned".localized,
                    MoneyCodec.currencyString(
                        fromMinorUnits: summary.totalPlannedAmount,
                        code: currencyCode(bundle) ?? "UZS"
                    )
                )
            )
        }

        if bundle.status == .draft, bundle.creatorId != currentUserId {
            parts.append("meta_waiting_finalize".localized)
        } else if bundle.status == .draft, !canFinalize(bundle, currentUserId: currentUserId) {
            parts.append("meta_finalize_expenses_first".localized)
        }

        // A middot, not a pipe: the pipe is a programmer separator and these
        // fragments sit on the most-read rows in a money thread.
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func canFinalize(_ bundle: ExpenseBundle, currentUserId: Int?) -> Bool {
        guard bundle.status == .draft else { return false }
        guard bundle.creatorId == currentUserId else { return false }

        guard let expenses = bundle.expenses else {
            let knownCount = bundle.summary?.expensesCount ?? 0
            return knownCount > 0
        }

        // The server's precondition, shared with bundle detail: an expense that
        // is partially accepted is already past finalize and cannot be
        // finalized again, so gating on `.finalized` alone stranded the creator
        // behind an impossible "finalize every expense first" footnote.
        return BundleFinalizeRule.canFinalize(expenses: expenses)
    }

    static func currencyCode(_ bundle: ExpenseBundle) -> String? {
        if let code = MoneyCodec.normalizedCurrencyCode(bundle.summary?.currencyCode) {
            return code
        }

        let codes = Set(bundle.expenses?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) } ?? [])
        return codes.count == 1 ? codes.first : nil
    }
}
