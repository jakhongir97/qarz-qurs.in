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
    let totalSpendMinorUnits: Int
    let netAmountMinorUnits: Int

    var totalSpendText: String {
        MoneyCodec.currencyString(fromMinorUnits: totalSpendMinorUnits)
    }

    var netText: String {
        netAmountMinorUnits == 0
            ? "label_settled".localized
            : MoneyCodec.currencyString(fromMinorUnits: abs(netAmountMinorUnits))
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
            totalSpendMinorUnits: expenses.reduce(0) { $0 + $1.totalPaid },
            netAmountMinorUnits: takes - owes
        )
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
    let userIdText: String
    let roleText: String
    let statusText: String

    init(member: GroupMember) {
        let displayName = member.resolvedFullName ?? String(format: "label_user_id".localized, member.userId)
        self.displayName = displayName
        initials = Self.initials(from: displayName)
        userIdText = String(format: "label_user_id".localized, member.userId)
        roleText = member.role.title.uppercased()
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
