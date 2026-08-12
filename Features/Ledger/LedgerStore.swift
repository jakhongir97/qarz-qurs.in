import Foundation

/// The personal notebook's one source of truth (spec §4, Cut 1), shared by
/// Home, Activity and the ledger screens so a settle recorded on one surface is
/// instantly true on the others.
///
/// Phone-only by design: every route it calls is mounted outside
/// `identity.verified` (backend §3.2) — this is the surface a zero-coverage,
/// no-MyID user gets to act on.
///
/// Against a server that predates the feature the list load answers 404. That
/// used to render as nothing at all, which made the notebook — the one thing a
/// phone-only user can do — depend on a deploy that has not happened on any
/// branch. It no longer does: a 404 switches the notebook to
/// `LocalLedgerNotebook`, its on-device copy, and the user writes, settles,
/// edits and cancels entries exactly as before. Nothing is lost when the
/// backend does ship, because rows are routed by their own id rather than by
/// the mode the store happens to be in: a locally-held row (negative id) is
/// always served locally, and both sets render in one list.
@MainActor
final class LedgerStore: ObservableObject {
    static let shared = LedgerStore()

    /// What every surface renders: the on-device rows first, then the server's.
    /// Recomputed by `republish()` — never assigned directly, so the two
    /// sources can never drift apart or double-count a row.
    @Published private(set) var entries: [PersonalLedgerEntry] = []
    /// Rows this phone holds (negative ids). The whole notebook when
    /// `/me/ledger-entries` 404s; still rendered, and still writable, when it
    /// does not.
    private var localEntries: [PersonalLedgerEntry] = []
    /// Rows the server holds (positive ids), including anything restored from
    /// the offline snapshot.
    private var serverEntries: [PersonalLedgerEntry] = []
    @Published private(set) var isLoading = false
    @Published private(set) var hasMore = false
    @Published private(set) var hasLoaded = false
    /// The pre-deploy server: `/me/ledger-entries` 404s, so the notebook runs
    /// entirely on this device. Not an error state and never rendered as one —
    /// the only difference the user can observe is that these rows are on their
    /// phone, which the "only in your notebook" chip already says.
    @Published private(set) var isUnavailable = false
    @Published var errorMessage: String?
    /// Non-nil when what is on screen came off disk rather than the wire, and
    /// carries the moment it was captured (§7). The surfaces render
    /// `OfflineSnapshotBanner` from it; nothing is ever shown as live.
    @Published private(set) var snapshotCapturedAt: Date?

    private let apiClient: APIClient
    private let reminderScheduler: LedgerReminderScheduler
    private let snapshotStore: DiskSnapshotStore
    /// The on-device notebook. Holds every row the server does not (or cannot)
    /// hold, and is the whole notebook whenever `/me/ledger-entries` 404s.
    private let localNotebook: LocalLedgerNotebook
    /// Which user's notebook is being cached. Set by the surfaces from
    /// `AppState.currentUser?.id` — a snapshot without it is never written, so
    /// one account's rows can never be restored into another's session.
    private var snapshotUserId: Int?
    /// The same persisted key-per-intent store the cash-loan commands use — the
    /// mechanism is generic (UserDefaults dict of intent → UUID) even though
    /// the class carries its first user's name.
    private let idempotencyStore: CashLoanIdempotencyStore
    private let pageSize = 50
    /// Why the last server mutation failed, so `create` can tell "this route is
    /// missing" apart from "this write was refused" without re-throwing through
    /// the `Bool`-returning API every caller already uses.
    private var lastMutationFailure: Error?
    /// Re-entrancy guard for the §0.0.23 replay, NOT a "migration completed"
    /// marker. A persisted completion flag would be a second source of truth
    /// able to strand rows the file still holds; the file emptying itself is
    /// the only marker that cannot lie, and re-scanning an empty array costs
    /// nothing. What must not happen is two passes running at once and posting
    /// the same row twice, which is what this prevents.
    private var isMigratingLocalEntries = false
    /// Rows the server refused outright (a 422 the user can do nothing about,
    /// say). Retrying them on every pull-to-refresh would be pure noise, so
    /// they are skipped for the rest of the session and tried again next
    /// launch. They stay on the phone and stay on screen throughout.
    private var migrationRefusedIds: Set<Int> = []
    /// True once `loadMore` has actually fetched rows BELOW the first page.
    ///
    /// A forced `loadInitial` re-reads page 1 only, so without this the pages
    /// the reader tapped for were dropped on every foreground return, every
    /// realtime event and every Home pull-to-refresh (Home is a permanently
    /// mounted tab root and forces the ledger from all three).
    ///
    /// It is deliberately NOT "serverEntries is longer than one page": a
    /// restored snapshot can also be longer than a page, and those rows were
    /// never paged to — they are last-known-good disk data that a live page 1
    /// must replace outright, with a fresh `hasMore` to page from.
    private var hasPagedBeyondFirstPage = false

    init(
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared,
        reminderScheduler: LedgerReminderScheduler? = nil,
        snapshotStore: DiskSnapshotStore = .shared,
        localNotebook: LocalLedgerNotebook = .shared
    ) {
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
        // Resolved in the body rather than as a default argument: the scheduler is
        // main-actor isolated and a default argument is evaluated in the *caller's*
        // context, which Swift 6 rejects. Same shape as `AppState.realtimeService`.
        self.reminderScheduler = reminderScheduler ?? LedgerReminderScheduler.shared
        self.snapshotStore = snapshotStore
        self.localNotebook = localNotebook
    }

    /// Called by the surfaces as the session becomes known. Restoring here
    /// rather than in `init` keeps the store constructible before login.
    func attachSession(userId: Int?) async {
        guard snapshotUserId != userId else { return }
        snapshotUserId = userId
        guard userId != nil else { return }
        // The on-device rows are not a cache of anything the server holds, so
        // they load unconditionally and before the network is consulted: on a
        // pre-deploy server they ARE the notebook, and the app must open on
        // them rather than on emptiness.
        localEntries = await localNotebook.entries(userId: userId)
        republish()
        if !localEntries.isEmpty {
            // Their due dates earn their reminders now, without waiting for a
            // network answer that may never come.
            await rescheduleReminders()
        }
        guard !hasLoaded else {
            // The list already loaded — another surface mounted first — so the
            // rows just read off disk have missed `loadInitial`'s replay
            // trigger and would sit on the phone until the next refresh. The
            // pass is idempotent, so calling it from both places is free.
            await migrateLocalEntries()
            return
        }
        await restoreSnapshot()
    }

    /// Renders the last-known-good notebook, marked as such. Returns whether
    /// anything was restored, so the caller can decide between the banner and
    /// an error.
    @discardableResult
    private func restoreSnapshot() async -> Bool {
        guard let snapshot = await snapshotStore.load(
            [PersonalLedgerEntry].self,
            surface: .ledgerEntries,
            userId: snapshotUserId
        ), !snapshot.value.isEmpty else {
            return false
        }
        // A snapshot only ever holds what the server sent (`save` is fed
        // `serverEntries`), so restoring it cannot resurrect a local row that
        // was since settled — the on-device file is that row's only authority.
        serverEntries = snapshot.value
        republish()
        snapshotCapturedAt = snapshot.capturedAt
        // Deliberately NOT `hasLoaded`: that flag means "the server has
        // answered", and it is the guard `loadInitial` reads. Setting it here
        // latched the notebook onto disk data for the whole launch — the
        // offline banner staying up on a device that was perfectly online.
        // A restore fills the screen; it never satisfies the fetch.
        //
        // Nor `hasMore`: a restored page cannot be paged from, and claiming
        // otherwise would fetch against a cursor from another session. For the
        // same reason these rows are not a paged tail: whatever they are, the
        // next live page 1 replaces them wholesale.
        hasMore = false
        hasPagedBeyondFirstPage = false
        return true
    }

    private func rescheduleReminders() async {
        await reminderScheduler.rescheduleAll(for: entries)
    }

    var openEntries: [PersonalLedgerEntry] {
        entries.filter(\.isOpen)
    }

    var settledEntries: [PersonalLedgerEntry] {
        entries.filter { $0.status == .settled }
    }

    // MARK: - Reads

    func loadInitial(force: Bool = false) async {
        guard !isLoading else { return }
        guard force || !hasLoaded else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let page: PersonalLedgerEntriesPage = try await apiClient.request(
                .meLedgerEntries(limit: pageSize)
            )
            if force, hasPagedBeyondFirstPage {
                // A forced reconcile re-reads page 1; the pages `loadMore`
                // fetched below it are still valid, and still where the reader
                // is looking. Merge page 1 over them rather than collapsing a
                // 150-row list back to 50 with the scroll offset clamped.
                //
                // `hasMore` is left alone on purpose: the cursor is still
                // `serverEntries.last`, and page 1's flag describes a boundary
                // this store has already paged past.
                let fresh = Set(page.items.map(\.id))
                serverEntries = page.items + serverEntries.filter { !fresh.contains($0.id) }
                republish()
            } else {
                serverEntries = page.items
                republish()
                hasMore = page.hasMore
                hasPagedBeyondFirstPage = false
            }
            hasLoaded = true
            isUnavailable = false
            // Live data replaces whatever the banner was explaining.
            snapshotCapturedAt = nil
            await snapshotStore.save(page.items, surface: .ledgerEntries, userId: snapshotUserId)
            await rescheduleReminders()
            // The server has answered, so it HAS a notebook — the one condition
            // §0.0.23's replay needs, and the reason this is the trigger rather
            // than `attachSession` (which returns early for a user id it has
            // already seen, and can run before any list load succeeds).
            await migrateLocalEntries()
        } catch {
            if Self.isFeatureMissing(error) {
                // The server has no notebook. This is not a failure and must
                // not read as one: the on-device notebook is the notebook now,
                // and it is already on screen from `attachSession`.
                isUnavailable = true
                hasLoaded = true
                hasMore = false
                await rescheduleReminders()
                return
            }
            // Offline: render the snapshot with its timestamp instead of an
            // error, but ONLY when there is nothing on screen already — a
            // failed refresh over live rows keeps the live rows (the
            // keep-stale rule every other surface follows). Local rows do not
            // count as "something on screen" here: they are never stale, and
            // letting them suppress the restore would hide the server's half.
            if ConnectivityFailure.isOffline(error), serverEntries.isEmpty,
               await restoreSnapshot() {
                return
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadMore() async {
        // The cursor must be the last row the SERVER sent. Paging from
        // `entries.last` would feed a local row's negative id to a keyset query
        // the moment the merged list ends on one.
        guard !isLoading, hasMore, let last = serverEntries.last else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let page: PersonalLedgerEntriesPage = try await apiClient.request(
                .meLedgerEntries(limit: pageSize, beforeId: last.id)
            )
            let known = Set(serverEntries.map(\.id))
            let unseen = page.items.filter { !known.contains($0.id) }
            serverEntries.append(contentsOf: unseen)
            if !unseen.isEmpty {
                // There are now rows below page 1 that only this pager knows
                // about — a forced reconcile must keep them.
                hasPagedBeyondFirstPage = true
            }
            republish()
            hasMore = page.hasMore
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    // MARK: - Writes (all phone-only tier)

    /// Create writes immediately — no draft/finalize/accept ceremony (spec §4).
    /// - Parameter formToken: identifies the FORM the entry was typed into, so
    ///   two deliberately identical entries (the same person, the same amount,
    ///   twice — a real thing in a market) are two intents, while every retry
    ///   from one form replays a single write. Without it the payload alone was
    ///   the intent, and a duplicated entry silently vanished into a replay of
    ///   the original while reporting success.
    func create(
        counterpartyName: String,
        counterpartyPhone: String?,
        direction: LedgerDirection,
        amountMinor: Int,
        currency: String,
        dueDate: String?,
        note: String?,
        formToken: String
    ) async -> Bool {
        // No server notebook: write the row on this phone. There is no
        // idempotency key because there is no transport to replay the write —
        // two saves of one form are two entries the user deliberately made.
        let writeLocally: () async -> Bool = {
            await self.performLocalMutation {
                let entry = try await self.localNotebook.create(
                    userId: self.snapshotUserId,
                    counterpartyName: counterpartyName,
                    counterpartyPhone: counterpartyPhone,
                    direction: direction,
                    amountMinor: amountMinor,
                    currency: currency,
                    dueDate: dueDate,
                    note: note
                )
                self.localEntries.insert(entry, at: 0)
                self.republish()
            }
        }
        if isUnavailable {
            return await writeLocally()
        }

        let request = CreateLedgerEntryRequest(
            counterpartyName: counterpartyName,
            counterpartyPhone: counterpartyPhone,
            direction: direction.rawValue,
            amountMinor: amountMinor,
            currency: currency,
            dueDate: dueDate,
            note: note
        )
        // One key per user intent, fingerprinted on the payload: retrying the
        // same entry replays it, while a genuinely different entry (any field
        // changed) mints its own key.
        let intent = [
            "ledger-create", "v2", formToken, counterpartyName, counterpartyPhone ?? "-",
            "\(direction.rawValue)", "\(amountMinor)", currency,
            dueDate ?? "-", note ?? "-"
        ].joined(separator: "|")

        let wrote = await performMutation(intent: intent) {
            let response: APIResponse<PersonalLedgerEntry> = try await self.apiClient.request(
                .meLedgerEntries(),
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: self.idempotencyStore.key(for: intent)]
            )
            self.upsert(response.data, insertFirst: true)
        }
        // The latch is only set by a COMPLETED list load, and the "+" button is
        // tappable on the first frame — so the very first entry a new user
        // writes can race ahead of it and be posted to a route that is not
        // there. Discovering the absence here is just as good: latch now and
        // keep the row, rather than answering "something went wrong" and
        // dropping what they typed.
        if !wrote, Self.isFeatureMissing(lastMutationFailure) {
            isUnavailable = true
            return await writeLocally()
        }
        return wrote
    }

    /// "Karim 200 000 berdi": nil amount settles the remainder (the server's
    /// own default). The key clears on every resolved answer, so tomorrow's
    /// second partial settle of the same figure is a new intent, not a replay.
    func settle(entryId: Int, amountMinor: Int?) async -> Bool {
        if Self.isLocalRow(entryId) {
            return await performLocalMutation {
                let entry = try await self.localNotebook.settle(
                    userId: self.snapshotUserId,
                    entryId: entryId,
                    amountMinor: amountMinor
                )
                self.upsertLocal(entry)
            }
        }
        // The progress ALREADY recorded is part of the intent. Two equal
        // installments on the same entry — the normal repayment pattern — are
        // two different acts, and keying only on (entry, amount) made the
        // second one replay the first's stored response: the app reported
        // success and the money was never recorded. Settled-to-date differs
        // between them, while a retry of one installment keeps it constant,
        // so the key stays replay-safe exactly where it should be.
        let settledSoFar = entries.first { $0.id == entryId }?.settledMinor ?? 0
        let intent = [
            "ledger-settle", "v2", "\(entryId)", "\(settledSoFar)",
            amountMinor.map(String.init) ?? "remaining"
        ].joined(separator: "|")
        return await performMutation(intent: intent) {
            let response: APIResponse<PersonalLedgerEntry> = try await self.apiClient.request(
                .settleLedgerEntry(id: entryId),
                method: "POST",
                body: SettleLedgerEntryRequest(amountMinor: amountMinor),
                headers: [APIClientHeaders.idempotencyKey: self.idempotencyStore.key(for: intent)]
            )
            self.upsert(response.data)
        }
    }

    func void(entryId: Int) async -> Bool {
        if Self.isLocalRow(entryId) {
            return await performLocalMutation {
                let entry = try await self.localNotebook.void(
                    userId: self.snapshotUserId,
                    entryId: entryId
                )
                self.upsertLocal(entry)
            }
        }
        let intent = "ledger-void|v1|\(entryId)"
        return await performMutation(intent: intent) {
            let response: APIResponse<PersonalLedgerEntry> = try await self.apiClient.request(
                .voidLedgerEntry(id: entryId),
                method: "POST",
                headers: [APIClientHeaders.idempotencyKey: self.idempotencyStore.key(for: intent)]
            )
            self.upsert(response.data)
        }
    }

    /// PATCH — allowed only while the entry is status 1 (409 `ledger.not_editable`).
    func update(entryId: Int, request: UpdateLedgerEntryRequest) async -> Bool {
        if Self.isLocalRow(entryId) {
            return await performLocalMutation {
                let entry = try await self.localNotebook.update(
                    userId: self.snapshotUserId,
                    entryId: entryId,
                    request: request
                )
                self.upsertLocal(entry)
            }
        }
        errorMessage = nil
        do {
            let response: APIResponse<PersonalLedgerEntry> = try await apiClient.request(
                .meLedgerEntry(id: entryId),
                method: "PATCH",
                body: request
            )
            upsert(response.data)
            await rescheduleReminders()
            // PATCH carries no Idempotency-Key so it does not go through
            // `performMutation`, but the offline snapshot must still follow the
            // edit — otherwise a corrected amount reverts to its old value the
            // next time the notebook is restored from disk.
            await snapshotStore.save(serverEntries, surface: .ledgerEntries, userId: snapshotUserId)
            return true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    // MARK: - Migration (§0.0.23)

    /// Replays the rows this phone holds onto the server that can now hold them.
    ///
    /// Build 51 shipped the notebook on-device because `POST /me/ledger-entries`
    /// 404'd; the route went live on 2026-08-13, so those rows have to move —
    /// and moving them must not cost anything they carry. §0.0.23's four extra
    /// fields carry the row's original date, its settled progress and its final
    /// state, so a note written in May that was fully repaid in June arrives as
    /// one settled May row rather than as a fresh unconfirmed one dated today.
    ///
    /// Three rules this loop exists to keep:
    ///
    /// 1. **Per-row, and silent.** It deliberately does NOT go through
    ///    `performMutation`: that clears `errorMessage` on entry and sets it on
    ///    failure, so a batch through it would leave the user staring at
    ///    whichever row happened to fail last, about work they never asked for.
    ///    A row that fails simply stays on the phone, where it still renders and
    ///    still settles, and is tried again next launch.
    /// 2. **Delete only after a 2xx.** The local file is the only copy in
    ///    existence; a row removed before the server confirms it is a record the
    ///    user typed and nobody holds.
    /// 3. **Reconcile on the echoed `client_ref`, not on the response.** The
    ///    failure §0.0.23 mints that token for is a 201 that never arrives, and
    ///    the only place the answer can be read afterwards is on the fetched
    ///    server row.
    private func migrateLocalEntries() async {
        guard let userId = snapshotUserId else { return }
        // Nothing to replay onto a server that has no notebook.
        guard !isUnavailable, hasLoaded else { return }
        guard !isMigratingLocalEntries, !localEntries.isEmpty else { return }
        isMigratingLocalEntries = true
        defer { isMigratingLocalEntries = false }

        // First: rows the server already has. Their ref came back on a fetched
        // entry, which means the upload landed even though this device never
        // saw the answer. Nothing is re-posted — the local copy is retired.
        let uploadedRefs = Set(serverEntries.compactMap(\.clientRef))
        for entry in localEntries {
            guard let ref = entry.clientRef, uploadedRefs.contains(ref) else { continue }
            await retireLocalRow(entry.id, userId: userId)
        }

        var uploadedAny = false
        // Oldest first (−1 was written before −2), so the server's ids end up
        // in the order the user actually wrote the rows.
        for entry in localEntries.sorted(by: { $0.id > $1.id }) {
            guard !migrationRefusedIds.contains(entry.id) else { continue }
            // A row without a name, an amount or its own timestamp cannot be
            // replayed faithfully, so it stays where it is rather than being
            // uploaded distorted.
            guard let request = CreateLedgerEntryRequest(migrating: entry) else { continue }

            // Keyed on the ref rather than on the payload, and therefore stable
            // across launches: a replay of an upload whose response was lost
            // returns the server's existing row instead of writing a second one.
            //
            // Rows written by build 51 predate `client_ref` and have none on
            // disk, so they fall back to their local id — which is unique only
            // within one notebook, hence the user id in the key. Those rows
            // cannot be reconciled by ref on a later launch; the persisted
            // idempotency key is the only thing standing between a lost 201 and
            // a duplicate, which is exactly what it is for.
            let intent = "ledger-migrate|v1|\(userId)|\(request.clientRef ?? "row-\(entry.id)")"
            do {
                let response: APIResponse<PersonalLedgerEntry> = try await apiClient.request(
                    .meLedgerEntries(),
                    method: "POST",
                    body: request,
                    headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
                )
                idempotencyStore.clear(for: intent)
                // `insertFirst` keeps the keyset cursor honest: `loadMore` pages
                // from `serverEntries.last`, and a just-created row carries the
                // highest id the server has ever issued — appending it would
                // make the next page request ask for everything before it.
                upsert(response.data, insertFirst: true)
                await retireLocalRow(entry.id, userId: userId)
                uploadedAny = true
            } catch {
                if Self.isFeatureMissing(error) {
                    // The route is gone again (an older deploy answering behind
                    // the same host). Stop the whole pass and go back to being
                    // the on-device notebook; nothing has been lost.
                    isUnavailable = true
                    return
                }
                if Self.isTerminalRefusal(error) {
                    idempotencyStore.clear(for: intent)
                    migrationRefusedIds.insert(entry.id)
                }
                // No `errorMessage`: this is background work the user did not
                // ask for, and their row is still on screen either way.
            }
        }

        if uploadedAny {
            await rescheduleReminders()
            await snapshotStore.save(serverEntries, surface: .ledgerEntries, userId: userId)
        }
    }

    /// Drops a local row once the server holds it. A failed file rewrite is not
    /// escalated: the row stays in the file, `republish()` already hides it
    /// behind the server's copy of the same `client_ref`, and the next launch
    /// retires it again.
    private func retireLocalRow(_ entryId: Int, userId: Int) async {
        do {
            try await localNotebook.delete(userId: userId, entryId: entryId)
            localEntries.removeAll { $0.id == entryId }
            republish()
        } catch {
            // Nothing to do and nothing to say — see above.
        }
    }

    /// Session end: the notebook is one user's private data and must not
    /// survive into the next session (`AppState.resetSessionScopedCaches`).
    ///
    /// This clears memory only. The on-device rows stay in their per-user file,
    /// because they are not a cache of anything: purging them at logout would
    /// delete records no server holds a copy of. They come back when that same
    /// user signs in, they are unreachable from any other account, and
    /// `purgeLocalNotebook` removes them when the account itself is deleted.
    func reset() {
        Task { await reminderScheduler.cancelAll() }
        snapshotUserId = nil
        snapshotCapturedAt = nil
        entries = []
        localEntries = []
        serverEntries = []
        hasMore = false
        hasPagedBeyondFirstPage = false
        hasLoaded = false
        isUnavailable = false
        errorMessage = nil
        isLoading = false
        isMigratingLocalEntries = false
        // Per-session only: the next session gets a fresh attempt at whatever
        // this one's server refused.
        migrationRefusedIds = []
    }

    /// Account deletion — the one moment the user has asked for their own rows
    /// to be gone. Called from `AppState.deleteAccount` while the user id is
    /// still known, since afterwards nothing can name the file to remove.
    func purgeLocalNotebook(userId: Int?) async {
        await localNotebook.purge(userId: userId)
        localEntries = []
        republish()
    }

#if DEBUG
    /// The screenshot rig seeds decoded fixtures directly — its transport
    /// refuses every request on purpose, so there is no network path to load
    /// them through. DEBUG-only: nothing in a shipped build may write the
    /// notebook without the server saying so.
    func adoptForDebug(_ seeded: [PersonalLedgerEntry]) {
        serverEntries = seeded
        republish()
        hasLoaded = true
    }
#endif

    // MARK: - Internals

    private func performMutation(
        intent: String,
        _ work: @escaping () async throws -> Void
    ) async -> Bool {
        errorMessage = nil
        lastMutationFailure = nil
        do {
            try await work()
            idempotencyStore.clear(for: intent)
            // Due-day reminders follow the entries: a settle or void cancels
            // them, a new or re-dated entry earns them (§6's local half).
            await rescheduleReminders()
            await snapshotStore.save(serverEntries, surface: .ledgerEntries, userId: snapshotUserId)
            return true
        } catch {
            // Same discipline as the cash-loan commands: a terminal refusal
            // (403/404/409/422 — including `ledger.idempotency_key_reused`)
            // spends the key; a timeout, 429 or 5xx keeps it so the retry
            // replays instead of double-writing.
            if Self.isTerminalRefusal(error) {
                idempotencyStore.clear(for: intent)
            }
            lastMutationFailure = error
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    /// A local write cannot be replayed by a retrying transport and has no
    /// server copy to reconcile against, so it needs neither an idempotency key
    /// nor a snapshot: the on-device file is written synchronously inside
    /// `work`, and is itself the record. Reminders still follow the rows.
    private func performLocalMutation(_ work: @escaping () async throws -> Void) async -> Bool {
        errorMessage = nil
        do {
            try await work()
            await rescheduleReminders()
            return true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    private func upsert(_ entry: PersonalLedgerEntry, insertFirst: Bool = false) {
        if let index = serverEntries.firstIndex(where: { $0.id == entry.id }) {
            serverEntries[index] = entry
        } else if insertFirst {
            serverEntries.insert(entry, at: 0)
        } else {
            serverEntries.append(entry)
        }
        republish()
    }

    private func upsertLocal(_ entry: PersonalLedgerEntry) {
        if let index = localEntries.firstIndex(where: { $0.id == entry.id }) {
            localEntries[index] = entry
        } else {
            localEntries.insert(entry, at: 0)
        }
        republish()
    }

    /// The one place `entries` is assigned. On-device rows lead because they
    /// are the rows this user typed themselves and the only ones that exist at
    /// all against a pre-deploy server.
    ///
    /// The `client_ref` filter is what stops the §0.0.23 migration from showing
    /// the user two of everything. The two id spaces cannot collide, so a plain
    /// concatenation was safe for as long as a row could only be in one of
    /// them — but a migrated row exists in BOTH for the moment between its 201
    /// and the local file being rewritten, and permanently if that rewrite (or
    /// the response) never lands. The echoed ref is the only thing that can
    /// identify the two as one row, which is precisely what §0.0.23 mints it
    /// for.
    private func republish() {
        let uploadedRefs = Set(serverEntries.compactMap(\.clientRef))
        let pendingLocal = localEntries.filter { entry in
            guard let ref = entry.clientRef else { return true }
            return !uploadedRefs.contains(ref)
        }
        entries = pendingLocal + serverEntries
    }

    /// Ids below zero are minted by `LocalLedgerNotebook`; the server's are
    /// always positive (§0.0.23 confirms it, so this test survives the
    /// migration). Routing each write by its row — rather than by whether the
    /// last load happened to 404 — means a locally-held entry keeps working on
    /// the day the backend ships underneath it.
    ///
    /// Internal rather than private: the detail screen has to make the same
    /// judgement before it mounts anything that names a server-side record
    /// (attachments pin to an `attachable_id`, and a negative one names
    /// nothing), and it must be the same test, not a second literal.
    /// `nonisolated` because it reads nothing: a view asking "is this row only
    /// on this phone?" should not have to hop the main actor for an integer
    /// comparison.
    nonisolated static func isLocalRow(_ id: Int) -> Bool { id < 0 }

    private static func isTerminalRefusal(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        if payload.code == "ledger.idempotency_key_reused" { return true }
        switch payload.status {
        case 403, 404, 409, 422:
            return true
        default:
            return false
        }
    }

    /// "This server has no notebook." 405 counts alongside 404: a deploy that
    /// mounts the collection path for some other verb answers Method Not
    /// Allowed, which is the same absence wearing a different number.
    private static func isFeatureMissing(_ error: Error?) -> Bool {
        guard let error, case APIError.serverError(let payload) = error else { return false }
        return payload.status == 404 || payload.status == 405
    }
}
