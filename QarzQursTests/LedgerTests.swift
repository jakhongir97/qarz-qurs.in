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

    /// Activity is the screen that pages; Home is a permanently mounted tab root
    /// that forces the ledger on every foreground return, every realtime event
    /// and its own pull-to-refresh. A forced reconcile re-reads page 1 ONLY, so
    /// replacing the list with it silently threw away every page the reader had
    /// tapped for — on a screen they were not even looking at.
    func testAForcedReloadKeepsThePagesTheReaderAlreadyTappedFor() async throws {
        let suiteName = "LedgerPager.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let client = APIClient(tokenStore: LedgerFixTokenStore()) { request in
            let paging = request.url?.query?.contains("before_id=40") ?? false
            let json = paging
                ? #"{"items":[{"id":39,"counterparty_name":"Older","amount_minor":100,"status":1},{"id":38,"counterparty_name":"Oldest","amount_minor":100,"status":1}],"has_more":false}"#
                : #"{"items":[{"id":41,"counterparty_name":"Newest","amount_minor":100,"status":1},{"id":40,"counterparty_name":"New","amount_minor":100,"status":1}],"has_more":true}"#
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (Data(json.utf8), response)
        }
        // No `attachSession`, so the snapshot store is never named a user and
        // writes nothing: this test touches no disk.
        let store = LedgerStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
        )

        await store.loadInitial()
        await store.loadMore()
        XCTAssertEqual(store.entries.map(\.id), [41, 40, 39, 38])
        XCTAssertFalse(store.hasMore, "the pager reached the end of the list")

        // The foreground return / realtime event / Home pull-to-refresh.
        await store.loadInitial(force: true)

        XCTAssertEqual(
            store.entries.map(\.id),
            [41, 40, 39, 38],
            "a forced page-1 reconcile must not collapse the pages below it"
        )
        XCTAssertFalse(
            store.hasMore,
            "page 1's has_more describes a boundary the pager is already past"
        )
    }

    /// The tail kept above is the PAGER's tail. A restored snapshot can be
    /// longer than one page too (a mutation saves the whole list), but those
    /// rows came off disk and cannot be paged from — a live page 1 has to
    /// replace them outright, with a `hasMore` the pager can actually use.
    /// Keeping them on a mere "longer than the page" test would strand the list
    /// on disk data with paging switched off.
    func testARestoredSnapshotIsNotMistakenForAPagedTail() async throws {
        let suiteName = "LedgerRestoredTail.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LedgerRestoredTail-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let snapshots = DiskSnapshotStore(rootDirectory: root.appendingPathComponent("Snapshots"))
        await snapshots.save(
            (1...3).map { PersonalLedgerEntry(id: $0, counterpartyName: "Cached \($0)", amountMinor: 100) },
            surface: .ledgerEntries,
            userId: 42
        )

        let client = APIClient(tokenStore: LedgerFixTokenStore()) { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil
            )!
            return (Data(#"{"items":[{"id":9,"counterparty_name":"Live","amount_minor":200,"status":1}],"has_more":true}"#.utf8), response)
        }
        let store = LedgerStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults),
            snapshotStore: snapshots,
            localNotebook: LocalLedgerNotebook(rootDirectory: root.appendingPathComponent("Notebook"))
        )

        await store.attachSession(userId: 42)
        XCTAssertEqual(store.entries.count, 3, "the restore fills the screen")

        // Home's first pass forces the load, exactly as it does after login.
        await store.loadInitial(force: true)

        XCTAssertEqual(store.entries.map(\.id), [9], "disk rows are replaced by the live page")
        XCTAssertTrue(store.hasMore, "and the live page's cursor is what the pager gets")
    }
}

private final class LedgerFixTokenStore: SessionTokenStore {
    private var token: String? = "token"
    var isLoggedIn: Bool { token != nil }
    func saveToken(_ token: String) -> Bool { self.token = token; return true }
    func getToken() -> String? { token }
    func clearToken() { token = nil }
}

/// The notebook against a server that has no notebook — which is every server
/// that exists today: `/me/ledger-entries` is unbuilt on every wepay branch, and
/// production runs older code still.
///
/// This is the path an App Store reviewer takes. They tap "Skip for now" at the
/// identity step and land in the app with a phone-only token; if writing a name
/// and an amount does not work there, the only thing in the app that does
/// anything is the passport screen, which is what guideline 5.1.1(v) was cited
/// for. So these are not edge cases — they are the product.
final class LocalLedgerNotebookTests: XCTestCase {
    private var root: URL!

    override func setUp() {
        super.setUp()
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LocalNotebookTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
        super.tearDown()
    }

    /// Every notebook route answers 404 by default: that IS the deployed server.
    @MainActor
    private func makeStore(
        status: @escaping (String, String) -> Int = { _, _ in 404 },
        body: @escaping (String) -> String = { _ in #"{"message":"Not Found"}"# },
        capturedURLs: URLCapture? = nil
    ) -> (LedgerStore, String) {
        let suiteName = "LocalNotebookTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let tokenStore = LedgerTokenStore(token: "phone-only-token")
        let client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            capturedURLs?.record(request.url)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status(path, request.httpMethod ?? "GET"),
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body(path).utf8), response)
        }
        let store = LedgerStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults),
            // Isolated too, and for a reason worth stating: the shared snapshot
            // store lives in Application Support, so without this a store built
            // here restored the PREVIOUS test's rows through `attachSession` and
            // the assertions passed or failed on another test's data.
            snapshotStore: DiskSnapshotStore(rootDirectory: root.appendingPathComponent("Snapshots")),
            localNotebook: LocalLedgerNotebook(rootDirectory: root.appendingPathComponent("Notebook"))
        )
        return (store, suiteName)
    }

    @MainActor
    private func write(
        _ store: LedgerStore,
        name: String = "Karim",
        amount: Int = 200_000,
        direction: LedgerDirection = .theyOweMe,
        formToken: String = "form-1"
    ) async -> Bool {
        await store.create(
            counterpartyName: name,
            counterpartyPhone: nil,
            direction: direction,
            amountMinor: amount,
            currency: "UZS",
            dueDate: nil,
            note: nil,
            formToken: formToken
        )
    }

    @MainActor
    func testAServerWithNoNotebookStillGetsAWorkingNotebook() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        XCTAssertTrue(store.isUnavailable, "404 means the server has no notebook")

        let result1 = await write(store)
        XCTAssertTrue(result1)

        XCTAssertNil(store.errorMessage, "a local write must not report a failure")
        XCTAssertEqual(store.entries.count, 1)
        let entry = store.entries[0]
        XCTAssertLessThan(entry.id, 0, "locally held rows use negative ids so they can never collide with the server's")
        XCTAssertEqual(entry.counterpartyName, "Karim")
        XCTAssertTrue(entry.isOpen)
    }

    /// The "+" button is tappable on the first frame, before the list load has
    /// answered — so the very first entry a new user writes can beat the latch.
    /// It must be kept, not answered with "something went wrong".
    @MainActor
    func testAWriteThatRacesTheLatchIsKeptRatherThanLost() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        XCTAssertFalse(store.isUnavailable, "nothing has discovered the absence yet")

        let result2 = await write(store)
        XCTAssertTrue(result2)

        XCTAssertTrue(store.isUnavailable, "the failed POST is just as good a discovery as the failed GET")
        XCTAssertNil(store.errorMessage)
        XCTAssertEqual(store.entries.count, 1)
        XCTAssertLessThan(store.entries[0].id, 0)
    }

    /// No server holds a copy, so logout must not take them — but the next
    /// account must never see them either.
    @MainActor
    func testRowsOutliveTheStoreForTheirOwnUserAndForNobodyElse() async {
        let (first, suite1) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite1) }
        await first.attachSession(userId: 7)
        await first.loadInitial()
        let result3 = await write(first)
        XCTAssertTrue(result3)

        let (same, suite2) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite2) }
        await same.attachSession(userId: 7)
        XCTAssertEqual(same.entries.map(\.counterpartyName), ["Karim"], "the same user gets their own notebook back")

        let (other, suite3) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite3) }
        await other.attachSession(userId: 8)
        XCTAssertTrue(other.entries.isEmpty, "another account must never be handed these rows")
    }

    @MainActor
    func testSettlingLocallyTakesPartAndThenClosesTheEntry() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        let result4 = await write(store)
        XCTAssertTrue(result4)
        let id = store.entries[0].id

        let result5 = await store.settle(entryId: id, amountMinor: 50_000)
        XCTAssertTrue(result5)
        XCTAssertEqual(store.entries[0].settledMinor, 50_000)
        XCTAssertEqual(store.entries[0].remainingMinor, 150_000)
        XCTAssertTrue(store.entries[0].isOpen)

        // nil is "the whole remainder", the server's own default.
        let result6 = await store.settle(entryId: id, amountMinor: nil)
        XCTAssertTrue(result6)
        XCTAssertEqual(store.entries[0].status, .settled)
        XCTAssertEqual(store.entries[0].remainingMinor, 0)
        XCTAssertTrue(store.openEntries.isEmpty)
        XCTAssertEqual(store.settledEntries.map(\.id), [id])
    }

    /// Terminal is terminal locally too, and it must refuse in the server's own
    /// words so the sentence the user reads is already translated.
    @MainActor
    func testASettledEntryRefusesFurtherWritesTheWayTheServerWould() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        let result7 = await write(store)
        XCTAssertTrue(result7)
        let id = store.entries[0].id
        let result8 = await store.settle(entryId: id, amountMinor: nil)
        XCTAssertTrue(result8)

        let result9 = await store.settle(entryId: id, amountMinor: 1_000)
        XCTAssertFalse(result9)
        XCTAssertNotNil(store.errorMessage)
        XCTAssertEqual(store.entries[0].status, .settled, "a refused write must not move the row")

        let result10 = await store.void(entryId: id)
        XCTAssertFalse(result10)
        XCTAssertEqual(store.entries[0].status, .settled)
    }

    @MainActor
    func testOverSettlingIsRefusedAndLeavesTheRowAlone() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        let result11 = await write(store)
        XCTAssertTrue(result11)
        let id = store.entries[0].id

        let result12 = await store.settle(entryId: id, amountMinor: 200_001)
        XCTAssertFalse(result12)
        XCTAssertEqual(store.entries[0].settledMinor, 0)
        XCTAssertNotNil(store.errorMessage)
    }

    @MainActor
    func testVoidingKeepsTheRowAsCancelled() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        let result13 = await write(store)
        XCTAssertTrue(result13)
        let id = store.entries[0].id

        let result14 = await store.void(entryId: id)
        XCTAssertTrue(result14)
        XCTAssertEqual(store.entries.count, 1, "cancelling keeps the record — the copy promises nothing is deleted")
        XCTAssertEqual(store.entries[0].status, .void)
        XCTAssertTrue(store.openEntries.isEmpty)
    }

    /// The edit form always submits every field, so a cleared due date is an
    /// explicit instruction — the same reading the PATCH encoder buys with a null.
    @MainActor
    func testEditingClearsTheFieldsTheFormCleared() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        _ = await store.create(
            counterpartyName: "Karim",
            counterpartyPhone: "+998901234567",
            direction: .theyOweMe,
            amountMinor: 200_000,
            currency: "UZS",
            dueDate: "2026-09-01",
            note: "guruch",
            formToken: "form-1"
        )
        let id = store.entries[0].id

        var request = UpdateLedgerEntryRequest()
        request.counterpartyName = "Karim aka"
        request.amountMinor = 250_000
        let result15 = await store.update(entryId: id, request: request)
        XCTAssertTrue(result15)

        XCTAssertEqual(store.entries[0].counterpartyName, "Karim aka")
        XCTAssertEqual(store.entries[0].amountMinor, 250_000)
        XCTAssertNil(store.entries[0].dueDate, "an omitted clearable field is a clear, not a keep")
        XCTAssertNil(store.entries[0].note)
    }

    /// Deletion is the one moment the user asked for these rows to be gone.
    @MainActor
    func testPurgeRemovesTheNotebookForGood() async {
        let (store, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        let result16 = await write(store)
        XCTAssertTrue(result16)

        await store.purgeLocalNotebook(userId: 7)
        XCTAssertTrue(store.entries.isEmpty)

        let (reopened, suite2) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite2) }
        await reopened.attachSession(userId: 7)
        XCTAssertTrue(reopened.entries.isEmpty, "purge must reach the file, not just the screen")
    }

    /// Local rows lead the merged list, so paging from `entries.last` would have
    /// fed a negative id to a keyset query the moment the list ended on one.
    @MainActor
    func testPagingUsesTheLastServerRowNotTheLocalOne() async {
        let capture = URLCapture()
        let (store, suite) = makeStore(
            status: { path, method in path.hasSuffix("/me/ledger-entries") && method == "GET" ? 200 : 404 },
            body: { _ in #"{"items":[{"id":41,"counterparty_name":"Server","amount_minor":100,"status":1}],"has_more":true}"# },
            capturedURLs: capture
        )
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.attachSession(userId: 7)
        await store.loadInitial()
        // A create still 404s (only GET is served), so this row lands locally.
        let result17 = await write(store, name: "OnThisPhone")
        XCTAssertTrue(result17)
        XCTAssertEqual(store.entries.first?.counterpartyName, "OnThisPhone", "local rows lead the list")

        await store.loadMore()

        let cursors = capture.queries.compactMap { $0 }.filter { $0.contains("before_id") }
        XCTAssertEqual(cursors.count, 1)
        XCTAssertTrue(cursors[0].contains("before_id=41"), "the cursor must be the server's last row, got \(cursors[0])")
    }

    /// The §0.0.23 replay retires the local row's id while the reader may be
    /// looking at it: the detail sheet is held on the numeric id its presenter
    /// captured, so the row it renders would vanish into "entry missing" a
    /// second or two after it was tapped. The row itself survives — same
    /// `client_ref`, new id — which is the identity `LedgerEntryDetailView`
    /// falls back on. Both halves are pinned here: the opening id stops
    /// resolving, and the ref still does.
    @MainActor
    func testAReplayedRowKeepsTheClientRefAnOpenSheetFallsBackOn() async {
        let (offline, suite) = makeStore()
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await offline.attachSession(userId: 7)
        await offline.loadInitial()
        let result18 = await write(offline, name: "Karim")
        XCTAssertTrue(result18)

        let openedId = offline.entries[0].id
        XCTAssertLessThan(openedId, 0, "the sheet is opened on a local id")
        guard let openedRef = offline.entries[0].clientRef else {
            return XCTFail("a local row is minted with its ref, before any upload is attempted")
        }

        // The deploy lands and the list comes back holding the server's copy of
        // that same row — the ref this phone minted, echoed.
        let (online, suite2) = makeStore(
            status: { path, method in
                path.hasSuffix("/me/ledger-entries") && method == "GET" ? 200 : 404
            },
            body: { _ in
                """
                {"items":[{"id":88,"counterparty_name":"Karim","amount_minor":200000,
                 "currency":"UZS","status":1,"client_ref":"\(openedRef)"}],"has_more":false}
                """
            }
        )
        defer { UserDefaults().removePersistentDomain(forName: suite2) }

        await online.attachSession(userId: 7)
        await online.loadInitial()

        XCTAssertEqual(online.entries.map(\.id), [88], "the local copy is retired once the server holds the row")
        XCTAssertNil(
            online.entries.first { $0.id == openedId },
            "the id the sheet was opened on no longer names anything"
        )
        XCTAssertEqual(
            online.entries.first { $0.clientRef == openedRef }?.id,
            88,
            "the ref it falls back on still resolves, to the migrated row"
        )
    }
}

/// Records every URL the transport was handed, so a test can assert on the query
/// string rather than only on the path.
final class URLCapture: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [URL?] = []

    func record(_ url: URL?) {
        lock.lock()
        storage.append(url)
        lock.unlock()
    }

    var queries: [String?] {
        lock.lock()
        defer { lock.unlock() }
        return storage.map { $0?.query }
    }
}

/// The receipts store's load state, which is what arms "Pul oldim".
///
/// `hasLoaded` latches only on an ANSWER, so a load that failed was
/// indistinguishable from one still in flight — and the pair thread, which is
/// the app's only entry to the receive-cash sheet, hid the creditor's one way
/// to record cash for the rest of the screen visit with no error and no retry.
/// The 404 is the separate case that must keep hiding it: that is a feature the
/// backend has not shipped, not a failure.
@MainActor
final class CashReceiptsLoadStateTests: XCTestCase {

    private func makeStore(status: Int, body: String = "{}") -> (CashReceiptsStore, String) {
        let suiteName = "CashReceiptsLoadStateTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let tokenStore = LedgerTokenStore(token: "phone-only-token")
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
        let store = CashReceiptsStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
        )
        return (store, suiteName)
    }

    func testAFailedLoadIsStillAnAttempt() async {
        let (store, suite) = makeStore(status: 500)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertFalse(store.hasLoaded, "nothing was loaded")
        XCTAssertTrue(
            store.didAttemptInitialLoad,
            "the store has stopped waiting, so the control must not stay hidden on it"
        )
        XCTAssertFalse(store.isUnavailable, "a 5xx is a failure, not a missing feature")
        XCTAssertNotNil(store.errorMessage)
    }

    func testTheMissingFeature404StillLatchesUnavailable() async {
        let (store, suite) = makeStore(status: 404)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertTrue(store.isUnavailable, "a pre-deploy server hides every receipt affordance")
        XCTAssertTrue(store.hasLoaded)
        XCTAssertTrue(store.didAttemptInitialLoad)
        XCTAssertNil(store.errorMessage, "a feature the backend has not shipped is not an error")
    }

    func testASuccessfulLoadCountsAsAnAttemptToo() async {
        let (store, suite) = makeStore(status: 200, body: #"{"items":[],"has_more":false}"#)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()

        XCTAssertTrue(store.hasLoaded)
        XCTAssertTrue(store.didAttemptInitialLoad)
    }

    /// Session end: the next user must wait for their own answer.
    func testResetForgetsTheAttempt() async {
        let (store, suite) = makeStore(status: 500)
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()
        XCTAssertTrue(store.didAttemptInitialLoad)

        store.reset()
        XCTAssertFalse(store.didAttemptInitialLoad)
        XCTAssertFalse(store.hasLoaded)
    }

    /// The gate the pair thread applies to "Pul oldim", asserted as the store
    /// state it reads: a failure must NOT hide the control (the creditor gets a
    /// button that can retry), a 404 must.
    func testTheReceiveCashGateOpensAfterAFailureButNeverAfterA404() async {
        let (failed, failedSuite) = makeStore(status: 500)
        defer { UserDefaults().removePersistentDomain(forName: failedSuite) }
        await failed.loadInitial()
        XCTAssertTrue(
            (failed.hasLoaded || failed.didAttemptInitialLoad) && failed.isAvailable,
            "a 5xx must not hide the creditor's only way to record cash"
        )

        let (missing, missingSuite) = makeStore(status: 404)
        defer { UserDefaults().removePersistentDomain(forName: missingSuite) }
        await missing.loadInitial()
        XCTAssertFalse(
            (missing.hasLoaded || missing.didAttemptInitialLoad) && missing.isAvailable,
            "a pre-deploy server has no receipts routes; the control stays hidden"
        )
    }
}

/// Hands out one scripted response per REQUEST, repeating the last one once the
/// script runs out. Lock-guarded: the transport closure is not main-actor
/// isolated.
private final class ScriptedTransport: @unchecked Sendable {
    private let lock = NSLock()
    private var script: [(Int, String)]
    private var lastServed: (Int, String)?
    private var requestCount = 0

    init(_ script: [(Int, String)]) {
        self.script = script
    }

    func next() -> (Int, String) {
        lock.lock()
        defer { lock.unlock() }
        requestCount += 1
        guard !script.isEmpty else { return lastServed ?? (500, "{}") }
        let step = script.removeFirst()
        lastServed = step
        return step
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return requestCount
    }
}

/// Why every Activity re-read trigger passes `force: true`.
///
/// `loadInitial` early-returns once `hasLoaded` latches, so pull-to-refresh, the
/// tab return and the foreground return would all be no-ops against the receipts
/// inbox — the card would keep showing whatever the one `.task` on first
/// appearance managed to fetch, including nothing.
@MainActor
final class CashReceiptsForcedReloadTests: XCTestCase {

    private func makeStore(_ script: [(Int, String)]) -> (CashReceiptsStore, ScriptedTransport, String) {
        let suiteName = "CashReceiptsForcedReloadTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let tokenStore = LedgerTokenStore(token: "phone-only-token")
        let transport = ScriptedTransport(script)
        let client = APIClient(tokenStore: tokenStore) { request in
            let (status, body) = transport.next()
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
        let store = CashReceiptsStore(
            apiClient: client,
            idempotencyStore: CashLoanIdempotencyStore(defaults: defaults)
        )
        return (store, transport, suiteName)
    }

    private static let empty = #"{"items":[],"has_more":false}"#
    private static let onePending = #"{"items":[{"id":7,"receiver_id":1,"payer_id":2,"viewer_role":"payer","amount_minor":50000,"currency":"UZS","status":1}],"has_more":false}"#

    func testAnUnforcedReloadCannotRefreshAnInboxThatAlreadyAnswered() async {
        let (store, transport, suite) = makeStore([
            (200, Self.empty),
            (200, Self.onePending)
        ])
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()
        XCTAssertTrue(store.receipts.isEmpty)

        await store.loadInitial()
        XCTAssertEqual(transport.count, 1, "the hasLoaded latch swallowed the second read")
        XCTAssertTrue(store.receipts.isEmpty)

        await store.loadInitial(force: true)
        XCTAssertEqual(transport.count, 2)
        XCTAssertEqual(store.receipts.map(\.id), [7], "only force gets past the latch")
    }

    func testAForcedReloadRecoversAnInboxWhoseFirstLoadFailed() async {
        let (store, _, suite) = makeStore([
            (500, "{}"),
            (200, Self.onePending)
        ])
        defer { UserDefaults().removePersistentDomain(forName: suite) }

        await store.loadInitial()
        XCTAssertTrue(store.receipts.isEmpty)
        XCTAssertNotNil(store.errorMessage)

        await store.loadInitial(force: true)
        XCTAssertEqual(store.receipts.map(\.id), [7])
        XCTAssertTrue(store.hasLoaded)
        XCTAssertNil(store.errorMessage, "the retry answered; the stale banner must go")
        XCTAssertFalse(store.isUnavailable)
    }
}
