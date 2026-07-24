import SwiftUI

struct GroupProfileSnapshot {
    let title: String
    /// Nil when the group has none: a literal "No description" placeholder is
    /// noise on the one dominant surface of the screen.
    let description: String?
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

    /// The figure itself. Direction is stated in words by `netDirectionText`,
    /// so the amount runs unsigned — a leading hyphen is the easiest thing on
    /// the screen to miss, and owe vs. owed is the fact that matters most.
    /// A mixed position keeps its signs, since each currency runs its own way.
    var netText: String {
        if isMixedNet {
            return MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: netByCurrency)
                ?? "label_settled".localized
        }
        guard !netByCurrency.isEmpty else { return "label_settled".localized }
        return Self.currencySummary(netByCurrency.mapValues { Swift.abs($0) })
    }

    /// The eyebrow above the figure: the direction of the money, in words.
    var netDirectionText: String {
        guard !isMixedNet else { return "label_your_net_position".localized }
        switch netTone {
        case .caution:
            return "label_you_owe_group".localized
        case .positive:
            return "label_group_owes_you".localized
        case .neutral:
            return "label_your_net_position".localized
        }
    }

    private var isMixedNet: Bool {
        netByCurrency.values.contains(where: { $0 > 0 }) &&
        netByCurrency.values.contains(where: { $0 < 0 })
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
        let description = normalizedText(group?.description)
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
            // People who left or were removed are still returned by the
            // members endpoint; counting them would tell the user the group
            // has more people in it than it does.
            memberCount: members.filter { $0.status == .active || $0.status == .invited }.count,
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

    // One monogram rule app-wide: the group wears the same initials in the
    // hero as it does in every avatar circle that names it.
    private static func initials(from title: String) -> String {
        AppAvatar.initials(from: title)
    }

    private static func createdAtText(from rawValue: String?) -> String {
        guard
            let rawValue,
            let date = ISO8601DateFormatter().date(from: rawValue)
        else {
            return "unknown".localized
        }

        return AppDateFormat.date(date)
    }
}

struct GroupMemberPresentation {
    let displayName: String
    let roleText: String
    /// Nil for the default (active) case. A status that every row repeats
    /// carries no information, and "Active" also names the group's own state
    /// in the hero — two different meanings for one word.
    let statusText: String?
    /// Left/removed people stay in the list but must not read as present.
    let isDeparted: Bool

    // Monograms come from `AppAvatar` so one person wears one monogram in
    // every list in the app.
    init(member: GroupMember) {
        displayName = member.resolvedFullName ?? "member".localized
        roleText = member.role.title
        statusText = Self.statusText(for: member.status)
        isDeparted = member.status == .left || member.status == .removed
    }

    private static func statusText(for status: MemberStatus) -> String? {
        switch status {
        case .invited:
            return "status_invited".localized
        case .active:
            return nil
        case .left:
            return "status_left".localized
        case .removed:
            return "status_removed".localized
        }
    }
}

/// Plural-aware count copy. The project ships no `.stringsdict`, and Russian
/// needs three forms where English needs two, so the catalog carries one key
/// per form and the count picks between them — "1 расходы" and "Add 1 Members"
/// are broken copy on a money screen.
enum GroupCountCopy {
    static func membersInGroup(_ count: Int) -> String {
        text(count, "plural_members_in_group_one", "plural_members_in_group_few", "plural_members_in_group_many")
    }

    static func addMembers(_ count: Int) -> String {
        text(count, "plural_add_members_one", "plural_add_members_few", "plural_add_members_many")
    }

    static func expenses(_ count: Int) -> String {
        text(count, "plural_expenses_one", "plural_expenses_few", "plural_expenses_many")
    }

    static func openDebts(_ count: Int) -> String {
        text(count, "plural_open_debts_one", "plural_open_debts_few", "plural_open_debts_many")
    }

    static func bundles(_ count: Int) -> String {
        text(count, "plural_bundles_one", "plural_bundles_few", "plural_bundles_many")
    }

    private static func text(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        String(format: key(for: count, one: one, few: few, many: many).localized, count)
    }

    private static func key(for count: Int, one: String, few: String, many: String) -> String {
        let absolute = Swift.abs(count)
        switch LocalizationManager.shared.language {
        case .russian:
            let lastTwo = absolute % 100
            let last = absolute % 10
            if (11...14).contains(lastTwo) { return many }
            if last == 1 { return one }
            if (2...4).contains(last) { return few }
            return many
        case .english, .uzbek:
            // Uzbek does not inflect the noun after a numeral, and English
            // needs only singular vs. plural.
            return absolute == 1 ? one : many
        }
    }
}
