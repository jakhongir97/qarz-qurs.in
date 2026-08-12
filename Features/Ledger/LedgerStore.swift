import Foundation

/// The personal notebook's one source of truth (spec §4, Cut 1), shared by
/// Home, Activity and the ledger screens so a settle recorded on one surface is
/// instantly true on the others.
///
/// Phone-only by design: every route it calls is mounted outside
/// `identity.verified` (backend §3.2) — this is the surface a zero-coverage,
/// no-MyID user gets to act on. Against a server that predates the feature the
/// list load answers 404, which is remembered as "unavailable" and renders as
/// nothing at all — never an error banner on Home for a feature the server has
/// not shipped yet.
@MainActor
final class LedgerStore: ObservableObject {
    static let shared = LedgerStore()

    @Published private(set) var entries: [PersonalLedgerEntry] = []
    @Published private(set) var isLoading = false
    @Published private(set) var hasMore = false
    @Published private(set) var hasLoaded = false
    /// The pre-deploy server: `/me/ledger-entries` 404s. Surfaces render no
    /// ledger UI and no error; the next session retries.
    @Published private(set) var isUnavailable = false
    @Published var errorMessage: String?
    /// Non-nil when what is on screen came off disk rather than the wire, and
    /// carries the moment it was captured (§7). The surfaces render
    /// `OfflineSnapshotBanner` from it; nothing is ever shown as live.
    @Published private(set) var snapshotCapturedAt: Date?

    private let apiClient: APIClient
    private let reminderScheduler: LedgerReminderScheduler
    private let snapshotStore: DiskSnapshotStore
    /// Which user's notebook is being cached. Set by the surfaces from
    /// `AppState.currentUser?.id` — a snapshot without it is never written, so
    /// one account's rows can never be restored into another's session.
    private var snapshotUserId: Int?
    /// The same persisted key-per-intent store the cash-loan commands use — the
    /// mechanism is generic (UserDefaults dict of intent → UUID) even though
    /// the class carries its first user's name.
    private let idempotencyStore: CashLoanIdempotencyStore
    private let pageSize = 50

    init(
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared,
        reminderScheduler: LedgerReminderScheduler = .shared,
        snapshotStore: DiskSnapshotStore = .shared
    ) {
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
        self.reminderScheduler = reminderScheduler
        self.snapshotStore = snapshotStore
    }

    /// Called by the surfaces as the session becomes known. Restoring here
    /// rather than in `init` keeps the store constructible before login.
    func attachSession(userId: Int?) async {
        guard snapshotUserId != userId else { return }
        snapshotUserId = userId
        guard !hasLoaded, userId != nil else { return }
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
        entries = snapshot.value
        snapshotCapturedAt = snapshot.capturedAt
        // Deliberately NOT `hasLoaded`: that flag means "the server has
        // answered", and it is the guard `loadInitial` reads. Setting it here
        // latched the notebook onto disk data for the whole launch — the
        // offline banner staying up on a device that was perfectly online.
        // A restore fills the screen; it never satisfies the fetch.
        //
        // Nor `hasMore`: a restored page cannot be paged from, and claiming
        // otherwise would fetch against a cursor from another session.
        hasMore = false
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
            entries = page.items
            hasMore = page.hasMore
            hasLoaded = true
            isUnavailable = false
            // Live data replaces whatever the banner was explaining.
            snapshotCapturedAt = nil
            await snapshotStore.save(page.items, surface: .ledgerEntries, userId: snapshotUserId)
            await rescheduleReminders()
        } catch {
            if Self.isFeatureMissing(error) {
                isUnavailable = true
                hasLoaded = true
                return
            }
            // Offline: render the snapshot with its timestamp instead of an
            // error, but ONLY when there is nothing on screen already — a
            // failed refresh over live rows keeps the live rows (the
            // keep-stale rule every other surface follows).
            if ConnectivityFailure.isOffline(error), entries.isEmpty,
               await restoreSnapshot() {
                return
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadMore() async {
        guard !isLoading, hasMore, let last = entries.last else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let page: PersonalLedgerEntriesPage = try await apiClient.request(
                .meLedgerEntries(limit: pageSize, beforeId: last.id)
            )
            let known = Set(entries.map(\.id))
            entries.append(contentsOf: page.items.filter { !known.contains($0.id) })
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

        return await performMutation(intent: intent) {
            let response: APIResponse<PersonalLedgerEntry> = try await self.apiClient.request(
                .meLedgerEntries(),
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: self.idempotencyStore.key(for: intent)]
            )
            self.upsert(response.data, insertFirst: true)
        }
    }

    /// "Karim 200 000 berdi": nil amount settles the remainder (the server's
    /// own default). The key clears on every resolved answer, so tomorrow's
    /// second partial settle of the same figure is a new intent, not a replay.
    func settle(entryId: Int, amountMinor: Int?) async -> Bool {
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
            await snapshotStore.save(entries, surface: .ledgerEntries, userId: snapshotUserId)
            return true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    /// Session end: the notebook is one user's private data and must not
    /// survive into the next session (`AppState.resetSessionScopedCaches`).
    func reset() {
        Task { await reminderScheduler.cancelAll() }
        snapshotUserId = nil
        snapshotCapturedAt = nil
        entries = []
        hasMore = false
        hasLoaded = false
        isUnavailable = false
        errorMessage = nil
        isLoading = false
    }

#if DEBUG
    /// The screenshot rig seeds decoded fixtures directly — its transport
    /// refuses every request on purpose, so there is no network path to load
    /// them through. DEBUG-only: nothing in a shipped build may write the
    /// notebook without the server saying so.
    func adoptForDebug(_ seeded: [PersonalLedgerEntry]) {
        entries = seeded
        hasLoaded = true
    }
#endif

    // MARK: - Internals

    private func performMutation(
        intent: String,
        _ work: @escaping () async throws -> Void
    ) async -> Bool {
        errorMessage = nil
        do {
            try await work()
            idempotencyStore.clear(for: intent)
            // Due-day reminders follow the entries: a settle or void cancels
            // them, a new or re-dated entry earns them (§6's local half).
            await rescheduleReminders()
            await snapshotStore.save(entries, surface: .ledgerEntries, userId: snapshotUserId)
            return true
        } catch {
            // Same discipline as the cash-loan commands: a terminal refusal
            // (403/404/409/422 — including `ledger.idempotency_key_reused`)
            // spends the key; a timeout, 429 or 5xx keeps it so the retry
            // replays instead of double-writing.
            if Self.isTerminalRefusal(error) {
                idempotencyStore.clear(for: intent)
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    private func upsert(_ entry: PersonalLedgerEntry, insertFirst: Bool = false) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else if insertFirst {
            entries.insert(entry, at: 0)
        } else {
            entries.append(entry)
        }
    }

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

    private static func isFeatureMissing(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        return payload.status == 404
    }
}
