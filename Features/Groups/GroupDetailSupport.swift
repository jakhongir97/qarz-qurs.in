import Foundation

struct GroupProfileSnapshot {
    let title: String
    let description: String
    let initials: String
    let statusText: String
    let isArchived: Bool
    let createdAtText: String
    let memberCount: Int
    let expenseCount: Int
    let openDebtsCount: Int
    let bundleCount: Int
    let totalSpendByCurrency: [String: Int]
    let netByCurrency: [String: Int]

    var totalSpendText: String {
        Self.currencySummary(totalSpendByCurrency)
    }

    var netText: String {
        MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: netByCurrency)
            ?? "label_settled".localized
    }

    var netTone: MoneyChatContextTone {
        if netByCurrency.values.contains(where: { $0 < 0 }) {
            return .caution
        }
        if netByCurrency.values.contains(where: { $0 > 0 }) {
            return .positive
        }
        return .neutral
    }

    static func make(
        group: AppGroup?,
        members: [GroupMember],
        expenses: [Expense],
        debts: [Debt],
        bundles: [ExpenseBundle]
    ) -> GroupProfileSnapshot {
        let title = normalizedText(group?.title) ?? "label_group".localized
        let description = normalizedText(group?.description) ?? "no_description".localized
        let takes = max(group?.currentUserTakesSum ?? group?.currentUserObligations?.takes ?? 0, 0)
        let owes = max(group?.currentUserOwesSum ?? group?.currentUserObligations?.owes ?? 0, 0)
        var totalSpendByCurrency: [String: Int] = [:]
        for expense in expenses {
            let code = MoneyCodec.normalizedCurrencyCode(expense.currencyCode) ?? "UZS"
            totalSpendByCurrency[code, default: 0] += expense.totalPaid
        }
        if totalSpendByCurrency.isEmpty {
            totalSpendByCurrency["UZS"] = 0
        }

        let takesByCurrency = group?.currentUserTakesByCurrency
            ?? group?.currentUserObligations?.takesByCurrency
            ?? [:]
        let owesByCurrency = group?.currentUserOwesByCurrency
            ?? group?.currentUserObligations?.owesByCurrency
            ?? [:]
        let hasCurrencyBreakdown = !takesByCurrency.isEmpty || !owesByCurrency.isEmpty
        var netByCurrency = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takesByCurrency,
            owesByCurrency: owesByCurrency
        )
        if !hasCurrencyBreakdown, netByCurrency.isEmpty, takes != owes {
            let code = MoneyCodec.normalizedCurrencyCode(group?.currentUserObligations?.currencyCode) ?? "UZS"
            netByCurrency[code] = takes - owes
        }

        return GroupProfileSnapshot(
            title: title,
            description: description,
            initials: initials(from: title),
            statusText: group?.status.title ?? "status_active".localized,
            isArchived: group?.status == .archived,
            createdAtText: createdAtText(from: group?.createdAt),
            memberCount: members.count,
            expenseCount: expenses.count,
            openDebtsCount: debts.filter { $0.status == .draft || $0.status == .active }.count,
            bundleCount: bundles.count,
            totalSpendByCurrency: totalSpendByCurrency,
            netByCurrency: netByCurrency
        )
    }

    private static func currencySummary(_ amountsByCurrency: [String: Int]) -> String {
        amountsByCurrency
            .sorted { lhs, rhs in CurrencyDisplaySupport.codeSort(lhs.key, rhs.key) }
            .map { code, amount in
                MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
            }
            .joined(separator: " + ")
    }

    private static func normalizedText(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func initials(from title: String) -> String {
        let words = title.split(whereSeparator: \.isWhitespace)
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private static func createdAtText(from rawValue: String?) -> String {
        guard
            let rawValue,
            let date = ISO8601DateFormatter().date(from: rawValue)
        else {
            return "unknown".localized
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

struct GroupMemberPresentation {
    let displayName: String
    let initials: String
    let roleText: String
    let statusText: String

    init(member: GroupMember) {
        let displayName = member.resolvedFullName ?? "member".localized
        self.displayName = displayName
        initials = Self.initials(from: displayName)
        roleText = member.role.title
        statusText = Self.statusText(for: member.status)
    }

    private static func initials(from displayName: String) -> String {
        let words = displayName.split(whereSeparator: \.isWhitespace)
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private static func statusText(for status: MemberStatus) -> String {
        switch status {
        case .invited:
            return "status_invited".localized
        case .active:
            return "status_active".localized
        case .left:
            return "status_left".localized
        case .removed:
            return "status_removed".localized
        }
    }
}
