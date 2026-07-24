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

    /// Relative for the last two days, day+month within this year, day+month+year
    /// beyond it. Same-day items also carry a short clock time — without it a
    /// thread with several transactions today gave no ordering cue at all.
    static func timeLabel(
        _ isoString: String?,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String,
        includesTimeOfDay: Bool = true,
        now: Date = Date()
    ) -> String? {
        guard let date = parseDate(isoString) else { return nil }
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return relativeLabel(todayLocalizationKey, date: date, includesTimeOfDay: includesTimeOfDay)
        }
        if calendar.isDateInYesterday(date) {
            return relativeLabel(yesterdayLocalizationKey, date: date, includesTimeOfDay: includesTimeOfDay)
        }
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
            return AppDateFormat.date(date)
        }
        return AppDateFormat.day(date)
    }

    private static func relativeLabel(
        _ key: String,
        date: Date,
        includesTimeOfDay: Bool
    ) -> String {
        guard includesTimeOfDay else { return key.localized }
        return "\(key.localized) \(shortTime(date))"
    }

    /// Locale-short clock time in the in-app language, so ru/uz users get a
    /// 24-hour reading rather than an English AM/PM one. Cached like
    /// AppDateFormat's templates because it runs per timeline row.
    private static var shortTimeFormatters: [String: DateFormatter] = [:]

    private static func shortTime(_ date: Date) -> String {
        let locale = LocalizationManager.shared.locale
        let formatter: DateFormatter
        if let cached = shortTimeFormatters[locale.identifier] {
            formatter = cached
        } else {
            let created = DateFormatter()
            created.locale = locale
            created.dateStyle = .none
            created.timeStyle = .short
            shortTimeFormatters[locale.identifier] = created
            formatter = created
        }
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
