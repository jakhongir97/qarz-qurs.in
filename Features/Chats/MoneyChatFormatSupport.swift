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

    /// One monogram rule app-wide, or the same person shows different initials on
    /// Home and in a chat. `AppAvatar` owns it; this stays only as the call site.
    static func initials(from name: String) -> String {
        AppAvatar.initials(from: name)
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

    /// A proof-grade receipt for the Share action on a single money card.
    ///
    /// The old share payload was a bare "title · amount" — it named neither the
    /// people, the moment, nor whether the record was confirmed, so it could not
    /// stand in as evidence. This assembles the four things a receipt needs:
    /// both parties, the amount, the exact date+time in Core `.receipt` style,
    /// and the confirmation status. Each line is dropped when its datum is
    /// missing rather than printing an empty label.
    ///
    /// `currentUserName` lets the sharer's own name replace the "you" sentinel
    /// the thread uses for the current user, so a pair receipt reads "Bakhtiyor,
    /// Sabina" instead of "Bakhtiyor, you".
    static func shareReceipt(
        for presentation: MoneyChatItemPresentation,
        currentUserName: String? = nil
    ) -> String {
        var lines: [String] = []

        if let title = cleanedName(presentation.title) {
            lines.append(title)
        }
        lines.append(presentation.amount)

        let parties = receiptParticipantNames(
            for: presentation,
            currentUserName: currentUserName
        )
        if !parties.isEmpty {
            lines.append(
                String(
                    format: "receipt_parties_format".localized,
                    parties.joined(separator: ", ")
                )
            )
        }

        // The exact settle time is the proof; fall back to the relative label
        // only when the raw instant never parsed.
        if let timestamp = cleanedName(
            presentation.createdAtDate.map(AppDateFormat.receipt) ?? presentation.timestamp
        ) {
            lines.append(timestamp)
        }

        if let status = cleanedName(presentation.status) {
            lines.append(String(format: "receipt_status_format".localized, status))
        }

        return lines.joined(separator: "\n")
    }

    /// Both sides of the record, de-duplicated and with the current-user "you"
    /// sentinel resolved to a real name (or dropped when unknown). Order is
    /// creator first, then any other tagged participants, then the sharer.
    private static func receiptParticipantNames(
        for presentation: MoneyChatItemPresentation,
        currentUserName: String?
    ) -> [String] {
        // The two thread call sites label the current user with one of these
        // keys; matching them lets us swap in the real name instead of leaking
        // "you"/"YOU" into shared proof.
        let youSentinels = Set(
            ["you", "label_you_lowercase", "label_you_caps"]
                .map { $0.localized.lowercased() }
        )

        var names: [String] = []
        if let sender = cleanedName(presentation.sender) {
            names.append(sender)
        }
        names += presentation.participantTags.compactMap { cleanedName($0.name) }
        if let currentUserName = cleanedName(currentUserName) {
            names.append(currentUserName)
        }

        var seen = Set<String>()
        return names.filter { name in
            let key = name.lowercased()
            guard !youSentinels.contains(key) else { return false }
            return seen.insert(key).inserted
        }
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
