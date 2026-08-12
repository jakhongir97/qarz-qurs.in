import Foundation
import UserNotifications

/// Due-day reminders for §4 notebook entries, scheduled ON THIS DEVICE.
///
/// This is the half of §6 that works at zero coverage: the backend's
/// `debts:send-due-reminders` job only knows about two-sided obligations, and a
/// notebook entry deliberately never reaches the server's notion of a debt. So
/// the reminder for "Karim owes me, due Friday" has to come from the phone that
/// wrote it — which is also the only place the entry exists.
///
/// Two notifications per entry: 09:00 local on the due day, and 09:00 three
/// days after (the same cadence as the server's `due_today` / `due_overdue`
/// pair). Both are cancelled the moment the entry settles or voids.
///
/// iOS keeps at most 64 pending notifications per app and silently drops the
/// rest, so the schedule is capped and sorted nearest-first: the reminders a
/// user is about to need are the ones that survive the ceiling.
@MainActor
final class LedgerReminderScheduler {
    static let shared = LedgerReminderScheduler()

    /// The OS ceiling. Held below 64 so pushes and any future local reminder
    /// of another kind are not crowded out by a long notebook.
    static let maxPendingReminders = 48
    static let overdueOffsetDays = 3
    static let reminderHour = 9
    private static let identifierPrefix = "ledger-due-"

    private let center: UNUserNotificationCenter?
    private let calendar: Calendar

    init(center: UNUserNotificationCenter? = .current(), calendar: Calendar = .current) {
        self.center = center
        self.calendar = calendar
    }

    /// Rebuilds the whole notebook's reminder set from the entries in hand.
    ///
    /// A full rebuild rather than per-entry bookkeeping: entries settle, void
    /// and change dates from three surfaces, and the set is small. Nothing is
    /// scheduled unless the user has already granted notification permission —
    /// this must never be the thing that raises the OS prompt (§1.1's rule: no
    /// promise the app cannot keep, and no ask at a moment nobody chose).
    func rescheduleAll(for entries: [PersonalLedgerEntry], now: Date = Date()) async {
        guard let center else { return }
        // Profile ▸ Push Notifications is the only switch a user can reach for,
        // and it is worded for all of them. `disablePushFlow` only stops the
        // server's half, so without this the notebook's own reminders survive
        // the toggle — and any later notebook write re-arms the whole set.
        guard PushNotificationManager.shared.isPushPreferenceEnabled else {
            await cancelAll()
            return
        }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional else {
            // Permission was declined or never asked: drop anything stale that
            // an earlier grant left behind, and schedule nothing new.
            await cancelAll()
            return
        }

        let pending = await center.pendingNotificationRequests()
        let staleIdentifiers = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: staleIdentifiers)

        for reminder in Self.reminders(for: entries, now: now, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            // Shaped like the scope-less pushes the app already routes: `type`
            // is what `ScopeContextResolver.resolveActivityDestination` matches
            // on, and with no scope in the payload the scoped resolve declines
            // first, so the tap lands on Activity where the notebook is. The
            // record id feeds `ActivityPushDestination.entityKey` so two
            // reminders in the same 09:00 batch do not collapse into one
            // another's dedupe window.
            content.userInfo = [
                "type": reminder.eventType,
                "ledger_entry_id": reminder.entryId,
                "payload": ["obligation_id": reminder.entryId]
            ]

            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute],
                    from: reminder.fireDate
                ),
                repeats: false
            )
            try? await center.add(
                UNNotificationRequest(
                    identifier: reminder.identifier,
                    content: content,
                    trigger: trigger
                )
            )
        }
    }

    /// Session end, or a notebook that just emptied.
    func cancelAll() async {
        guard let center else { return }
        let pending = await center.pendingNotificationRequests()
        let identifiers = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    // MARK: - The schedule itself (pure, and therefore testable)

    struct Reminder: Equatable {
        let identifier: String
        let entryId: Int
        let fireDate: Date
        let title: String
        let body: String
        /// The `data.type` this reminder is delivered under — one of
        /// `ActivityPushDestination.reminderEventTypes`, so the local
        /// notification routes through the same resolver as the server's.
        let eventType: String
    }

    /// Every reminder the notebook currently earns, nearest-first and capped.
    ///
    /// Only OPEN entries with a due date qualify: a settled or voided entry has
    /// nothing to remind anyone about, and an entry whose status this build
    /// cannot name is not acted on (`isOpen` is false for unknown values).
    /// Fire dates already in the past are dropped rather than delivered late.
    static func reminders(
        for entries: [PersonalLedgerEntry],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Reminder] {
        var reminders: [Reminder] = []

        for entry in entries where entry.isOpen {
            guard let dueDate = DateParser.parse(entry.dueDate) else { continue }
            guard let dueDay = calendar.date(
                bySettingHour: reminderHour,
                minute: 0,
                second: 0,
                of: calendar.startOfDay(for: dueDate)
            ) else { continue }

            let name = entry.counterpartyName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let displayName = (name?.isEmpty == false ? name : nil) ?? "user_default_name".localized
            let amount = MoneyCodec.currencyString(
                fromMinorUnits: entry.remainingMinor,
                code: entry.currency ?? "UZS"
            )
            // The notebook holds both directions, and the reminder is the app's
            // only unprompted output — so it has to say which way the money
            // runs, or the reader cannot tell whether to pay or to collect. A
            // row whose direction did not decode keeps the neutral wording.
            let dueBodyKey = entry.direction.map {
                $0 == .theyOweMe
                    ? "ledger_reminder_due_body_owed"
                    : "ledger_reminder_due_body_owing"
            } ?? "ledger_reminder_due_body"
            let overdueBodyKey = entry.direction.map {
                $0 == .theyOweMe
                    ? "ledger_reminder_overdue_body_owed"
                    : "ledger_reminder_overdue_body_owing"
            } ?? "ledger_reminder_overdue_body"

            if dueDay > now {
                reminders.append(
                    Reminder(
                        identifier: "\(identifierPrefix)\(entry.id)-due",
                        entryId: entry.id,
                        fireDate: dueDay,
                        title: "ledger_reminder_due_title".localized,
                        body: String(
                            format: dueBodyKey.localized,
                            displayName,
                            amount
                        ),
                        eventType: "due_today"
                    )
                )
            }

            if let overdueDay = calendar.date(byAdding: .day, value: overdueOffsetDays, to: dueDay),
               overdueDay > now {
                reminders.append(
                    Reminder(
                        identifier: "\(identifierPrefix)\(entry.id)-overdue",
                        entryId: entry.id,
                        fireDate: overdueDay,
                        title: "ledger_reminder_overdue_title".localized,
                        body: String(
                            format: overdueBodyKey.localized,
                            displayName,
                            amount
                        ),
                        eventType: "due_overdue"
                    )
                )
            }
        }

        // Nearest-first, then capped: the OS drops what exceeds its own ceiling
        // arbitrarily, so the app decides which reminders matter instead.
        return Array(
            reminders
                .sorted { $0.fireDate < $1.fireDate }
                .prefix(maxPendingReminders)
        )
    }
}
