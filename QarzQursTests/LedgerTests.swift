import XCTest
@testable import Qarz_Qurs

/// §4 Cut 1: the notebook is one-sided, phone-only, and must never be able to
/// poison a server-derived figure or empty a screen with one bad row.
final class LedgerDecodingTests: XCTestCase {

    private func decode(_ json: String) throws -> PersonalLedgerEntry {
        try JSONDecoder().decode(PersonalLedgerEntry.self, from: Data(json.utf8))
    }

    func testEntryDecodesTheWireShape() throws {
        let entry = try decode("""
        {"id":4,"counterparty_name":"Karim","counterparty_phone":"+998901112233",
         "direction":1,"amount_minor":500000,"currency":"UZS","settled_minor":200000,
         "due_date":"2026-09-01","note":"Osh","status":1,
         "created_at":"2026-08-12T09:00:00Z"}
        """)

        XCTAssertEqual(entry.counterpartyName, "Karim")
        XCTAssertEqual(entry.direction, .theyOweMe)
        XCTAssertEqual(entry.status, .unconfirmed)
        XCTAssertEqual(entry.remainingMinor, 300000)
        XCTAssertTrue(entry.isOpen)
    }

    /// The §1.5 forward-compat rule: an unknown enum decodes to nil, never
    /// throws — and an unknown status is NOT treated as open, because settle
    /// and void against a state this build cannot name only earns a 409.
    func testUnknownEnumsDecodeToNilAndAreNotOpen() throws {
        let entry = try decode("""
        {"id":5,"counterparty_name":"A","direction":97,"amount_minor":1000,
         "currency":"UZS","status":98}
        """)

        XCTAssertNil(entry.direction)
        XCTAssertNil(entry.status)
        XCTAssertFalse(entry.isOpen)
    }

    /// Cut 2's statuses decode today even though nothing emits them yet, so a
    /// flag-flipped server can never break the list.
    func testCutTwoStatusesDecode() throws {
        XCTAssertEqual(
            try decode(#"{"id":6,"status":2}"#).status,
            .claimPending
        )
        XCTAssertEqual(
            try decode(#"{"id":7,"status":3}"#).status,
            .converted
        )
    }

    /// One malformed row must not empty the notebook (the §0.2 lenient rule).
    func testPageDropsOnlyTheBadRow() throws {
        let page = try JSONDecoder().decode(PersonalLedgerEntriesPage.self, from: Data("""
        {"items":[
            {"id":1,"counterparty_name":"Ok","amount_minor":100,"status":1},
            {"counterparty_name":"missing id"},
            {"id":3,"counterparty_name":"Also ok","amount_minor":300,"status":1}],
         "has_more":true,"total_count":9}
        """.utf8))

        XCTAssertEqual(page.items.map(\.id), [1, 3])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.totalCount, 9)
    }

    /// A server that predates keyset metadata must still list.
    func testPageToleratesMissingPaginationMetadata() throws {
        let page = try JSONDecoder().decode(PersonalLedgerEntriesPage.self, from: Data(
            #"{"data":[{"id":1,"status":1}]}"#.utf8
        ))
        XCTAssertEqual(page.items.count, 1)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.totalCount)
    }

    func testRemainingNeverGoesNegative() throws {
        let entry = try decode(#"{"id":8,"amount_minor":100,"settled_minor":250,"status":1}"#)
        XCTAssertEqual(entry.remainingMinor, 0)
    }
}

/// The one-sided form's own rules: any E.164 phone from day one (no +998
/// restriction, ever), name and amount required, dates never inherited by a
/// duplicate.
final class LedgerDraftTests: XCTestCase {

    private func draft(phone: String) -> LedgerEntryDraft {
        var draft = LedgerEntryDraft()
        draft.name = "Karim"
        draft.amount = "1000"
        draft.phone = phone
        return draft
    }

    func testAnyValidE164PhoneIsAccepted() {
        for phone in ["+998901112233", "998901112233", "+7 495 123 45 67", "+1 (415) 555-2671"] {
            let normalized = draft(phone: phone).normalizedPhone
            XCTAssertNotNil(normalized, phone)
            XCTAssertEqual(normalized??.first, "+", phone)
        }
    }

    func testEmptyPhoneIsValidAndOptional() {
        let normalized = draft(phone: "  ").normalizedPhone
        XCTAssertNotNil(normalized)
        XCTAssertNil(normalized ?? nil)
        XCTAssertTrue(draft(phone: "").isValid)
    }

    func testJunkPhoneBlocksSubmit() {
        XCTAssertNil(draft(phone: "12").normalizedPhone)
        XCTAssertFalse(draft(phone: "12").isValid)
        XCTAssertNil(draft(phone: "abc123456").normalizedPhone)
    }

    func testNameAndPositiveAmountAreRequired() {
        var noName = LedgerEntryDraft()
        noName.amount = "1000"
        XCTAssertFalse(noName.isValid)

        var noAmount = LedgerEntryDraft()
        noAmount.name = "Karim"
        XCTAssertFalse(noAmount.isValid)

        var zero = LedgerEntryDraft()
        zero.name = "Karim"
        zero.amount = "0"
        XCTAssertFalse(zero.isValid)
    }

    func testDuplicateRebasesTheDueDateButEditKeepsIt() throws {
        let entry = PersonalLedgerEntry(
            id: 3,
            counterpartyName: "Karim",
            counterpartyPhone: "+998901112233",
            direction: .iOweThem,
            amountMinor: 250_000,
            currency: "UZS",
            settledMinor: 0,
            dueDate: "2026-08-08",
            note: "Osh",
            status: .unconfirmed,
            createdAt: "2026-08-01T00:00:00Z"
        )

        let duplicate = LedgerEntryDraft.duplicating(entry)
        XCTAssertEqual(duplicate.name, "Karim")
        XCTAssertEqual(duplicate.direction, .iOweThem)
        XCTAssertEqual(duplicate.note, "Osh")
        XCTAssertEqual(duplicate.amountMinor, 250_000)
        // Terms copy; the source's own date does not.
        XCTAssertNotEqual(duplicate.dueDate, "2026-08-08")

        // Editing corrects THIS entry, so its date stays its own.
        XCTAssertEqual(LedgerEntryDraft.editing(entry).dueDate, "2026-08-08")
    }
}

/// The store's contract with the network: writes carry an Idempotency-Key
/// header, a pre-deploy 404 is remembered as "unavailable" rather than shouted
/// as an error, and the notebook never survives a session.
@MainActor
final class LedgerStoreTests: XCTestCase {

    private func makeStore(
        status: @escaping (String, String) -> Int,
        body: @escaping (String) -> String,
        log: LedgerRequestLog = LedgerRequestLog()
    ) -> (LedgerStore, LedgerRequestLog, String) {
        let suiteName = "LedgerStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let tokenStore = LedgerTokenStore(token: "phone-only-token")
        let client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            let method = request.httpMethod ?? "GET"
            log.record(
                path: path,
                method: method,
                idempotencyKey: request.value(forHTTPHeaderField: "Idempotency-Key")
            )
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status(path, method),
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body(path).utf8), response)
        }
        let store = LedgerStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
        )
        return (store, log, suiteName)
    }

    func testCreateSendsAnIdempotencyKeyHeader() async {
        let (store, log, suite) = makeStore(
            status: { _, _ in 201 },
            body: { _ in #"{"data":{"id":1,"counterparty_name":"Karim","amount_minor":1000,"status":1}}"# }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        let created = await store.create(
            counterpartyName: "Karim",
            counterpartyPhone: nil,
            direction: .theyOweMe,
            amountMinor: 1000,
            currency: "UZS",
            dueDate: nil,
            note: nil,
            formToken: "form-1"
        )

        XCTAssertTrue(created)
        XCTAssertEqual(store.entries.map(\.id), [1])
        let key = log.entries.first { $0.method == "POST" }?.idempotencyKey
        XCTAssertNotNil(key)
        XCTAssertNotNil(UUID(uuidString: key ?? ""))
    }

    /// Retrying ONE form replays a single write; a deliberately identical second
    /// entry typed into a NEW form is a different intent.
    ///
    /// Both halves are money-critical. Without the first, two taps of Save write
    /// two debts. Without the second, writing "Karim 1000" twice on purpose —
    /// an ordinary thing in a market — silently replayed the first write and the
    /// second entry vanished while the app reported success.
    func testRetryReplaysButADeliberateSecondEntryDoesNot() async {
        let (store, log, suite) = makeStore(
            status: { _, _ in 500 },
            body: { _ in "{}" }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        // Same form, retried.
        for _ in 0..<2 {
            _ = await store.create(
                counterpartyName: "Karim", counterpartyPhone: nil, direction: .theyOweMe,
                amountMinor: 1000, currency: "UZS", dueDate: nil, note: nil,
                formToken: "form-1"
            )
        }
        // A second, byte-identical entry from a fresh form.
        _ = await store.create(
            counterpartyName: "Karim", counterpartyPhone: nil, direction: .theyOweMe,
            amountMinor: 1000, currency: "UZS", dueDate: nil, note: nil,
            formToken: "form-2"
        )
        // A different payload from the same form is also its own intent.
        _ = await store.create(
            counterpartyName: "Karim", counterpartyPhone: nil, direction: .theyOweMe,
            amountMinor: 2000, currency: "UZS", dueDate: nil, note: nil,
            formToken: "form-1"
        )

        let keys = log.entries.compactMap(\.idempotencyKey)
        XCTAssertEqual(keys.count, 4)
        // A 5xx keeps the key, so the retry replays instead of double-writing…
        XCTAssertEqual(keys[0], keys[1])
        // …a deliberate identical entry is NOT a replay…
        XCTAssertNotEqual(keys[1], keys[2])
        // …and neither is a different amount.
        XCTAssertNotEqual(keys[1], keys[3])
    }

    /// Two equal installments against one entry are two distinct acts. Keying
    /// only on (entry, amount) made the second replay the first: the app said
    /// "recorded" and the money was never written.
    func testEqualInstallmentsAreDistinctIntents() async {
        let (store, log, suite) = makeStore(
            status: { path, method in
                method == "POST" && path.hasSuffix("/settle") ? 200 : 200
            },
            body: { path in
                if path.hasSuffix("/settle") {
                    // Each settle answers with the progress it just made.
                    return #"{"data":{"id":1,"counterparty_name":"Karim","amount_minor":1000,"settled_minor":500,"status":1}}"#
                }
                return #"{"items":[{"id":1,"counterparty_name":"Karim","amount_minor":1000,"settled_minor":0,"status":1}],"has_more":false}"#
            }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()
        // First installment: settled_minor is 0 at the time of the request.
        _ = await store.settle(entryId: 1, amountMinor: 500)
        // Second installment of the SAME amount, now against settled_minor 500.
        _ = await store.settle(entryId: 1, amountMinor: 500)

        let settleKeys = log.entries
            .filter { $0.path.hasSuffix("/settle") }
            .compactMap(\.idempotencyKey)
        XCTAssertEqual(settleKeys.count, 2)
        XCTAssertNotEqual(
            settleKeys[0],
            settleKeys[1],
            "two equal installments must not share one idempotency key"
        )
    }

    /// The pre-deploy server: `/me/ledger-entries` does not exist yet. That is
    /// remembered as unavailable and shows NOTHING — never an error banner on
    /// Home for a feature the backend has not shipped.
    func testMissingEndpointIsUnavailableNotAnError() async {
        let (store, _, suite) = makeStore(
            status: { _, _ in 404 },
            body: { _ in #"{"message":"Not Found"}"# }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertTrue(store.isUnavailable)
        XCTAssertNil(store.errorMessage)
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testLoadKeepsOnlyOpenEntriesInTheOpenProjection() async {
        let (store, _, suite) = makeStore(
            status: { _, _ in 200 },
            body: { _ in """
            {"items":[
                {"id":1,"counterparty_name":"Open","amount_minor":100,"status":1},
                {"id":2,"counterparty_name":"Settled","amount_minor":100,"status":4},
                {"id":3,"counterparty_name":"Void","amount_minor":100,"status":5}],
             "has_more":false}
            """ }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertEqual(store.entries.count, 3)
        XCTAssertEqual(store.openEntries.map(\.id), [1])
        XCTAssertEqual(store.settledEntries.map(\.id), [2])
    }

    /// The notebook is one user's private data: session end wipes it.
    func testResetClearsEverything() async {
        let (store, _, suite) = makeStore(
            status: { _, _ in 200 },
            body: { _ in #"{"items":[{"id":1,"amount_minor":100,"status":1}],"has_more":true}"# }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()
        XCTAssertFalse(store.entries.isEmpty)

        store.reset()

        XCTAssertTrue(store.entries.isEmpty)
        XCTAssertFalse(store.hasLoaded)
        XCTAssertFalse(store.hasMore)
        XCTAssertNil(store.errorMessage)
    }
}

/// Lock-guarded because the transport closure is not main-actor isolated.
private final class LedgerRequestLog: @unchecked Sendable {
    struct Entry {
        let path: String
        let method: String
        let idempotencyKey: String?
    }

    private let lock = NSLock()
    private var storage: [Entry] = []

    func record(path: String, method: String, idempotencyKey: String?) {
        lock.lock()
        defer { lock.unlock() }
        storage.append(Entry(path: path, method: method, idempotencyKey: idempotencyKey))
    }

    var entries: [Entry] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}

private final class LedgerTokenStore: SessionTokenStore {
    private var token: String?
    private let lock = NSLock()

    var isLoggedIn: Bool { getToken() != nil }

    init(token: String?) {
        self.token = token
    }

    func saveToken(_ token: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        self.token = token
        return true
    }

    func getToken() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return token
    }

    func clearToken() {
        lock.lock()
        defer { lock.unlock() }
        token = nil
    }
}

/// §6's local half: due-day reminders for notebook entries, which the backend's
/// reminder job can never send because the entries never reach it.
@MainActor
final class LedgerReminderScheduleTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func entry(
        id: Int,
        due: String?,
        status: PersonalLedgerEntry.Status? = .unconfirmed,
        settled: Int = 0
    ) -> PersonalLedgerEntry {
        PersonalLedgerEntry(
            id: id,
            counterpartyName: "Karim",
            direction: .theyOweMe,
            amountMinor: 500_000,
            currency: "UZS",
            settledMinor: settled,
            dueDate: due,
            status: status,
            createdAt: "2026-08-01T00:00:00Z"
        )
    }

    private func date(_ iso: String) -> Date {
        DateParser.parse(iso)!
    }

    func testOpenEntryEarnsADueAndAnOverdueReminder() {
        let reminders = LedgerReminderScheduler.reminders(
            for: [entry(id: 1, due: "2026-08-20")],
            now: date("2026-08-12T10:00:00Z"),
            calendar: calendar
        )

        XCTAssertEqual(reminders.count, 2)
        XCTAssertEqual(reminders.map(\.entryId), [1, 1])
        // 09:00 local on the due day, then +3 days.
        let hours = reminders.map { calendar.component(.hour, from: $0.fireDate) }
        XCTAssertEqual(hours, [9, 9])
        let days = reminders.map { calendar.component(.day, from: $0.fireDate) }
        XCTAssertEqual(days, [20, 23])
        // Nearest first.
        XCTAssertLessThan(reminders[0].fireDate, reminders[1].fireDate)
    }

    func testSettledAndVoidEntriesEarnNothing() {
        let entries = [
            entry(id: 1, due: "2026-08-20", status: .settled, settled: 500_000),
            entry(id: 2, due: "2026-08-20", status: .void),
            // An unknown status is never acted on.
            entry(id: 3, due: "2026-08-20", status: nil)
        ]
        XCTAssertTrue(
            LedgerReminderScheduler.reminders(
                for: entries,
                now: date("2026-08-12T10:00:00Z"),
                calendar: calendar
            ).isEmpty
        )
    }

    func testEntriesWithoutADueDateEarnNothing() {
        XCTAssertTrue(
            LedgerReminderScheduler.reminders(
                for: [entry(id: 1, due: nil)],
                now: date("2026-08-12T10:00:00Z"),
                calendar: calendar
            ).isEmpty
        )
    }

    /// A reminder whose moment has passed is dropped, never delivered late —
    /// but the overdue one still fires if it is ahead.
    func testPastFireDatesAreDropped() {
        let reminders = LedgerReminderScheduler.reminders(
            for: [entry(id: 1, due: "2026-08-11")],
            now: date("2026-08-12T10:00:00Z"),
            calendar: calendar
        )
        XCTAssertEqual(reminders.count, 1)
        XCTAssertTrue(reminders[0].identifier.hasSuffix("-overdue"))

        // Both in the past: nothing at all.
        XCTAssertTrue(
            LedgerReminderScheduler.reminders(
                for: [entry(id: 1, due: "2026-07-01")],
                now: date("2026-08-12T10:00:00Z"),
                calendar: calendar
            ).isEmpty
        )
    }

    /// The OS drops whatever exceeds its 64-pending ceiling arbitrarily, so the
    /// app caps and sorts nearest-first: the soonest reminders survive.
    func testScheduleIsCappedNearestFirst() {
        let entries = (1...60).map { index in
            entry(id: index, due: "2026-\(index <= 15 ? "09" : "12")-\(String(format: "%02d", (index % 27) + 1))")
        }

        let reminders = LedgerReminderScheduler.reminders(
            for: entries,
            now: date("2026-08-12T10:00:00Z"),
            calendar: calendar
        )

        XCTAssertEqual(reminders.count, LedgerReminderScheduler.maxPendingReminders)
        XCTAssertLessThan(reminders.count, 64)
        XCTAssertEqual(reminders, reminders.sorted { $0.fireDate < $1.fireDate })
    }

    func testIdentifiersAreStablePerEntryAndKind() {
        let first = LedgerReminderScheduler.reminders(
            for: [entry(id: 7, due: "2026-08-20")],
            now: date("2026-08-12T10:00:00Z"),
            calendar: calendar
        )
        let second = LedgerReminderScheduler.reminders(
            for: [entry(id: 7, due: "2026-08-20")],
            now: date("2026-08-12T11:00:00Z"),
            calendar: calendar
        )
        XCTAssertEqual(first.map(\.identifier), second.map(\.identifier))
        XCTAssertEqual(Set(first.map(\.identifier)).count, 2)
    }
}

/// The fixes the 2026-08-12 adversarial review found, each pinned at the point
/// where getting it wrong costs the user money or a record.
@MainActor
final class LedgerReviewFixTests: XCTestCase {

    /// `amount_minor: null` means "settle the WHOLE remainder", so only a
    /// genuinely empty field may produce it. A stray "0" or a mid-keystroke
    /// "12." used to collapse to nil and silently close the entry — with the
    /// success haptic — and status 4 is terminal in Cut 1.
    func testOnlyAnEmptyFieldMeansTheWholeRemainder() {
        // The exact predicate the Confirm button is gated on.
        func isValid(_ text: String) -> Bool {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return true }
            guard let parsed = MoneyCodec.minorUnits(fromMajorString: trimmed), parsed > 0 else {
                return false
            }
            return true
        }

        XCTAssertTrue(isValid(""), "empty = settle the remainder")
        XCTAssertTrue(isValid("   "))
        XCTAssertTrue(isValid("500"))
        // Each of these previously became `nil` and settled everything.
        XCTAssertFalse(isValid("0"))
        XCTAssertFalse(isValid("0.00"))
        XCTAssertFalse(isValid("12."))
        XCTAssertFalse(isValid("."))
    }

    /// PATCH must be able to CLEAR a due date, a note or a phone. A synthesized
    /// encoder omits nil, which the server reads as "unchanged" — so the field
    /// silently came back and the local due-date reminder kept firing.
    func testUpdateRequestSendsExplicitNullsForClearedFields() throws {
        let request = UpdateLedgerEntryRequest(
            counterpartyName: "Karim",
            counterpartyPhone: nil,
            direction: 1,
            amountMinor: 100,
            currency: "UZS",
            dueDate: nil,
            note: nil
        )

        let data = try JSONEncoder().encode(request)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [String: Any]
        )

        // Present as keys, explicitly null as values.
        for key in ["due_date", "note", "counterparty_phone"] {
            XCTAssertTrue(json.keys.contains(key), "\(key) must be sent")
            XCTAssertTrue(json[key] is NSNull, "\(key) must be an explicit null")
        }
        XCTAssertEqual(json["counterparty_name"] as? String, "Karim")
        XCTAssertEqual(json["amount_minor"] as? Int, 100)
    }

    /// A restore fills the screen; it must never satisfy the fetch. Setting
    /// `hasLoaded` latched the notebook onto disk data for a whole launch and
    /// left the offline banner up on a device that was online.
    func testRestoringASnapshotStillAllowsTheLiveFetch() async throws {
        let suiteName = "LedgerRestore.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let snapshots = DiskSnapshotStore()
        await snapshots.purgeAll()
        await snapshots.save(
            [PersonalLedgerEntry(id: 9, counterpartyName: "Cached", amountMinor: 100)],
            surface: .ledgerEntries,
            userId: 42
        )
        defer { Task { await snapshots.purgeAll() } }

        let tokenStore = LedgerFixTokenStore()
        var served = 0
        let client = APIClient(tokenStore: tokenStore) { request in
            served += 1
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (Data(#"{"items":[{"id":1,"counterparty_name":"Live","amount_minor":200,"status":1}],"has_more":false}"#.utf8), response)
        }
        let store = LedgerStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults),
            snapshotStore: snapshots
        )

        // The restore happens first, exactly as the surfaces drive it…
        await store.attachSession(userId: 42)
        XCTAssertEqual(store.entries.map(\.counterpartyName), ["Cached"])
        XCTAssertNotNil(store.snapshotCapturedAt)

        // …and the ordinary, NON-forced load still reaches the server.
        await store.loadInitial()

        XCTAssertEqual(served, 1, "the live fetch must not be suppressed by a restore")
        XCTAssertEqual(store.entries.map(\.counterpartyName), ["Live"])
        XCTAssertNil(store.snapshotCapturedAt, "live data must clear the offline banner")
    }
}

private final class LedgerFixTokenStore: SessionTokenStore {
    private var token: String? = "token"
    var isLoggedIn: Bool { token != nil }
    func saveToken(_ token: String) -> Bool { self.token = token; return true }
    func getToken() -> String? { token }
    func clearToken() { token = nil }
}
