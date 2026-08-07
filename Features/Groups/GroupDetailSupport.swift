import SwiftUI

struct GroupProfileSnapshot {
    let title: String
    /// Nil when the group has none: a literal "No description" placeholder is
    /// noise on the one dominant surface of the screen.
    let description: String?
    let initials: String
    /// Nil for a group status this build does not know (handoff §19.1): the
    /// hero shows no status label rather than one the server never claimed.
    let statusText: String?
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

    /// A group that has never had money in it. "Settled" would claim a
    /// history — debts that existed and were resolved — that never happened,
    /// and the zero counts under it would state the same nothing three times.
    var hasActivity: Bool {
        expenseCount > 0
            || openDebtsCount > 0
            || bundleCount > 0
            || netByCurrency.values.contains(where: { $0 != 0 })
            || totalSpendByCurrency.values.contains(where: { $0 != 0 })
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
            // "Total spent" is what the group has committed to, not what has been
            // reimbursed between members. `total_paid` is now summed from the
            // payment ledger, so adding it up made the headline read 0 for a group
            // where the money moved outside the app — and made it FALL whenever a
            // new expense was logged next to older, already-reimbursed ones.
            totalSpendByCurrency[code, default: 0] += expense.plannedAmount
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
            // A group still loading keeps the old "Active" placeholder; a
            // LOADED group with a status this build does not know shows no
            // label at all rather than claiming "Active" (handoff §19.1).
            statusText: group == nil ? "status_active".localized : group?.status?.title,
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

    /// Laravel serializes `created_at` with microseconds
    /// (`2026-07-27T09:14:22.123456Z`), and a bare `ISO8601DateFormatter` has
    /// `.withFractionalSeconds` OFF by default, so it rejected every timestamp the
    /// server has ever sent — the hero read "Created Unknown" permanently. `DateParser`
    /// is the app's one tolerant reader (fractional seconds, plain internet date,
    /// timezone-less, date-only, epoch) and is what every other screen already uses.
    private static func createdAtText(from rawValue: String?) -> String {
        guard let date = DateParser.parse(rawValue) else {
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

    /// Nil also for a status this build does not know (handoff §19.1): no
    /// caption, never a state the server did not claim.
    private static func statusText(for status: MemberStatus?) -> String? {
        switch status {
        case .invited:
            return "status_invited".localized
        case .active, nil:
            return nil
        case .left:
            return "status_left".localized
        case .removed:
            return "status_removed".localized
        }
    }
}

/// Plural-aware count copy. Russian needs three forms where English needs two,
/// so the rule lives in `Localizable.stringsdict` and Foundation picks the form
/// — "1 расходы" and "Add 1 Members" are broken copy on a money screen.
enum GroupCountCopy {
    static func membersInGroup(_ count: Int) -> String {
        text(count, "members_in_group_count")
    }

    static func addMembers(_ count: Int) -> String {
        text(count, "add_members_count")
    }

    static func expenses(_ count: Int) -> String {
        text(count, "expenses_count")
    }

    static func openDebts(_ count: Int) -> String {
        text(count, "open_debts_count")
    }

    static func bundles(_ count: Int) -> String {
        text(count, "bundles_count")
    }

    private static func text(_ count: Int, _ key: String) -> String {
        // Without an explicit locale, Foundation picks the plural form from the
        // PROCESS locale, not the in-app language — so a Russian UI on an English
        // device got English plural rules and the wrong noun case until the next
        // cold launch. Passing it here covers all five counters at once.
        String(
            format: key.localized,
            locale: LocalizationManager.shared.locale,
            count
        )
    }
}
