import Foundation

enum MoneyChatTimelineItem: Identifiable {
    case expense(Expense)
    case debt(Debt)
    case bundle(ExpenseBundle)

    var id: String {
        switch self {
        case .expense(let expense): return "expense-\(expense.id)"
        case .debt(let debt): return "debt-\(debt.id)"
        case .bundle(let bundle): return "bundle-\(bundle.id)"
        }
    }

    var creatorId: Int {
        switch self {
        case .expense(let expense): return expense.creatorId
        case .debt(let debt): return debt.creatorId
        case .bundle(let bundle): return bundle.creatorId
        }
    }

    var createdAt: String? {
        switch self {
        case .expense(let expense): return expense.createdAt
        case .debt(let debt): return debt.createdAt
        case .bundle(let bundle): return bundle.createdAt
        }
    }
}

enum MoneyChatFormatSupport {
    static func timelineItems(
        expenses: [Expense] = [],
        debts: [Debt] = [],
        bundles: [ExpenseBundle] = []
    ) -> [MoneyChatTimelineItem] {
        let items = expenses.map(MoneyChatTimelineItem.expense)
            + debts.map(MoneyChatTimelineItem.debt)
            + bundles.map(MoneyChatTimelineItem.bundle)
        return sortedByCreatedAtAscending(items) { $0.createdAt }
    }

    static func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    static func initials(from name: String) -> String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    static func pairDisplayName(_ pair: Pair, currentUserId: Int?) -> String {
        if let name = cleanedName(pair.other?.fullName) {
            return name
        }

        if let users = pair.users {
            if let currentUserId,
               let otherName = users
                .first(where: { $0.id != currentUserId })?
                .fullName
                .flatMap(cleanedName) {
                return otherName
            }

            if let firstNamed = users
                .compactMap({ cleanedName($0.fullName) })
                .first {
                return firstNamed
            }
        }

        if let currentUserId {
            if let otherId = [pair.userMinId, pair.userMaxId]
                .compactMap({ $0 })
                .first(where: { $0 != currentUserId }) {
                return String(format: "user_id_format".localized, otherId)
            }
        }

        if let knownId = pair.userMinId ?? pair.userMaxId {
            return String(format: "user_id_format".localized, knownId)
        }

        return "user_default_name".localized
    }

    static func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        var seen = Set<Int>()
        return tags.filter { tag in
            seen.insert(tag.id).inserted
        }
    }

    static func parseDate(_ isoString: String?) -> Date? {
        DateParser.parse(isoString)
    }

    static func timeLabel(
        _ isoString: String?,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String
    ) -> String? {
        guard let date = parseDate(isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return todayLocalizationKey.localized }
        if calendar.isDateInYesterday(date) { return yesterdayLocalizationKey.localized }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    static func sortedByCreatedAtAscending<Item>(
        _ items: [Item],
        createdAt: (Item) -> String?
    ) -> [Item] {
        items.sorted { lhs, rhs in
            let leftDate = parseDate(createdAt(lhs)) ?? .distantPast
            let rightDate = parseDate(createdAt(rhs)) ?? .distantPast
            return leftDate < rightDate
        }
    }
}
