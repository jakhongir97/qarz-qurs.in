import Foundation

/// The private notebook's on-device copy — the notebook as it exists when the
/// server has no notebook at all.
///
/// **Why this exists.** `/me/ledger-entries` was unbuilt on every backend
/// branch when build 51 shipped, and production ran an older deploy still.
/// Against that server the list load 404s, which `LedgerStore` used to
/// remember as "unavailable" and render as nothing at
/// all. The consequence was the whole App Store problem: a phone-only user who
/// skipped MyID reached an app with no core functionality, so the passport
/// screen was the only thing in it that did anything — the precise shape of
/// rejection 5.1.1(v) against build 50. A notebook of names and amounts does
/// not need a server to be useful, so it no longer waits for one.
///
/// **What it is not.** Nothing here is shared, signed, or shown to the named
/// counterparty (spec §4): these rows are one person's private record, which is
/// exactly the kind of thing that belongs on their own phone. It works with no
/// signal, no verification, and no backend deploy.
///
/// Three rules the file layout enforces rather than documents:
/// 1. **Scoped by user id**, like `DiskSnapshotStore`:
///    `LocalNotebook/<userId>/entries.json`. One account's notebook can never
///    be restored into another account's session.
/// 2. **It outlives a session, unlike a snapshot.** A snapshot caches something
///    the server still holds, so `purgeAll()` at logout costs nothing; this file
///    is the only copy in existence, and purging it at logout would delete the
///    user's own records. It is removed when the account is deleted
///    (`AppState.deleteAccount`), which is the moment the user actually asked
///    for it to be gone.
/// 3. **Ids are negative**, allocated from −1 downwards. The server's ids are
///    positive, so the two id spaces cannot collide, `id < 0` is a reliable
///    "this row lives only on this phone" test, and `LedgerStore` can route
///    each write by its row rather than by the mode it happened to load in.
///    §0.0.23 pins the positive half of that guarantee, so the test survives
///    the migration rather than being retired by it.
///
/// **The route shipped on 2026-08-13**, and these rows now leave for it
/// (§0.0.23, `LedgerStore.migrateLocalEntries`) — but this file does not go
/// away with them. It is still the notebook whenever the list load 404s, it
/// still holds every row whose replay has not succeeded yet, and `create`
/// still writes here first when the server has no notebook to write to.
///
/// Refusals speak the server's own error contract (backend spec §3.2:
/// `ledger.not_editable`, `ledger.not_voidable`, `ledger.settle_exceeds_amount`)
/// so every message the user reads is the one `ErrorMessageResolver` already
/// localizes into all three languages — a local write and a server write fail
/// in the same words.
actor LocalLedgerNotebook {
    static let shared = LocalLedgerNotebook()

    private let fileManager: FileManager
    private let rootDirectory: URL

    private static let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// - Parameter rootDirectory: overrides where the notebook lives. Only tests
    ///   pass it, so each one gets its own tree instead of writing the real
    ///   Application Support directory — a test that settled an entry would
    ///   otherwise settle it in the simulator's actual notebook.
    init(fileManager: FileManager = .default, rootDirectory: URL? = nil) {
        self.fileManager = fileManager
        if let rootDirectory {
            self.rootDirectory = rootDirectory
            return
        }
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.rootDirectory = base.appendingPathComponent("LocalNotebook", isDirectory: true)
    }

    // MARK: - Reads

    /// Every locally-held row, newest first. An unknown user id reads as an
    /// empty notebook rather than as somebody else's.
    func entries(userId: Int?) -> [PersonalLedgerEntry] {
        guard let userId else { return [] }
        return load(userId: userId)
    }

    // MARK: - Writes

    /// Writes a row immediately — no draft, no finalize, no acceptance (spec §4).
    /// The caller's `formToken` is not needed here: a local create cannot be
    /// replayed by a retrying transport, so two saves of the same form are two
    /// deliberate entries, exactly as the user typed them.
    func create(
        userId: Int?,
        counterpartyName: String,
        counterpartyPhone: String?,
        direction: LedgerDirection,
        amountMinor: Int,
        currency: String,
        dueDate: String?,
        note: String?
    ) throws -> PersonalLedgerEntry {
        guard let userId else { throw Self.refusal(500, nil) }
        var rows = load(userId: userId)
        let now = Self.timestampFormatter.string(from: Date())
        let entry = PersonalLedgerEntry(
            id: Self.nextLocalId(in: rows),
            counterpartyName: counterpartyName,
            counterpartyPhone: counterpartyPhone,
            direction: direction,
            amountMinor: amountMinor,
            currency: currency,
            settledMinor: 0,
            dueDate: dueDate,
            note: note,
            status: .unconfirmed,
            createdAt: now,
            updatedAt: now,
            // Minted here, at the only moment a row comes into existence, and
            // written to disk with it — so it is already on the row long before
            // any upload is attempted (§0.0.23). That ordering is the whole
            // point: if the POST succeeds and its 201 is lost, the next launch
            // finds this same ref echoed on the server's copy and deletes the
            // local row instead of creating a second debt.
            clientRef: UUID().uuidString
        )
        rows.insert(entry, at: 0)
        try persist(rows, userId: userId)
        return entry
    }

    /// "Karim 200 000 berdi". A nil amount settles the whole remainder, the
    /// same default the server documents; the entry reaches status 4 exactly
    /// when nothing is left.
    func settle(userId: Int?, entryId: Int, amountMinor: Int?) throws -> PersonalLedgerEntry {
        try mutate(userId: userId, entryId: entryId) { entry in
            guard entry.isOpen else { throw Self.refusal(409, "ledger.not_editable") }
            let remaining = entry.remainingMinor
            let applied = amountMinor ?? remaining
            guard applied > 0 else { throw Self.refusal(422, "ledger.settle_exceeds_amount") }
            guard applied <= remaining else {
                throw Self.refusal(422, "ledger.settle_exceeds_amount")
            }
            let settled = (entry.settledMinor ?? 0) + applied
            return Self.rebuild(
                entry,
                settledMinor: settled,
                status: settled >= (entry.amountMinor ?? 0) ? .settled : .unconfirmed
            )
        }
    }

    /// Status 1 → 5. The row stays in the notebook as cancelled; nothing is
    /// deleted, which is what the confirmation copy promises.
    func void(userId: Int?, entryId: Int) throws -> PersonalLedgerEntry {
        try mutate(userId: userId, entryId: entryId) { entry in
            guard entry.isOpen else { throw Self.refusal(409, "ledger.not_voidable") }
            return Self.rebuild(entry, status: .void)
        }
    }

    /// The edit form, which always submits every field. A nil on one of the
    /// three clearable fields IS the instruction to clear it — the same reading
    /// `UpdateLedgerEntryRequest.encode(to:)` buys with an explicit null, so a
    /// due date deleted here really stops its reminder.
    func update(
        userId: Int?,
        entryId: Int,
        request: UpdateLedgerEntryRequest
    ) throws -> PersonalLedgerEntry {
        try mutate(userId: userId, entryId: entryId) { entry in
            guard entry.isOpen else { throw Self.refusal(409, "ledger.not_editable") }
            let amount = request.amountMinor ?? entry.amountMinor
            if let amount, amount < (entry.settledMinor ?? 0) {
                throw Self.refusal(422, "ledger.settle_exceeds_amount")
            }
            return Self.rebuild(
                entry,
                counterpartyName: request.counterpartyName ?? entry.counterpartyName,
                counterpartyPhone: request.counterpartyPhone,
                direction: request.direction.flatMap(LedgerDirection.init(rawValue:)) ?? entry.direction,
                amountMinor: amount,
                currency: request.currency ?? entry.currency,
                dueDate: request.dueDate,
                note: request.note
            )
        }
    }

    // MARK: - Migration (§0.0.23)

    /// Removes one row after the server has taken it over, and only then.
    ///
    /// This is the ONLY deletion the app performs on a row the user wrote, so
    /// the caller must have a 2xx (or the row's `client_ref` echoed on a fetched
    /// server row) in hand before calling it: nothing else in existence holds a
    /// copy. It throws on a failed write like every other mutator here, so a
    /// notebook that could not be rewritten keeps the row and retries next
    /// launch rather than silently losing it.
    ///
    /// Returns whether the row was there to begin with — a second call for the
    /// same row is a no-op, not an error, because a migration interrupted
    /// mid-flight is expected to be re-run.
    @discardableResult
    func delete(userId: Int?, entryId: Int) throws -> Bool {
        guard let userId else { throw Self.refusal(500, nil) }
        var rows = load(userId: userId)
        guard let index = rows.firstIndex(where: { $0.id == entryId }) else { return false }
        rows.remove(at: index)
        try persist(rows, userId: userId)
        return true
    }

    // MARK: - Purge

    /// Account deletion only. Logout deliberately does NOT reach this: the rows
    /// are the user's own and the server holds no copy to restore them from.
    ///
    /// A nil id used to make this a silent no-op — the worst possible answer at
    /// the one moment the user has been told their records are gone, since it
    /// leaves a file of counterparty names, phone numbers and amounts on the
    /// device. When no id can be named, take the whole tree: the notebook is
    /// per-install and lives under `Application Support/LocalNotebook`, so
    /// nothing is lost that this deletion was not already destroying. Its
    /// sibling `delete(userId:entryId:)` throws on the same nil rather than
    /// reporting a removal it did not make.
    func purge(userId: Int?) {
        guard let userId else {
            try? fileManager.removeItem(at: rootDirectory)
            return
        }
        try? fileManager.removeItem(at: directoryURL(userId: userId))
    }

    // MARK: - Internals

    private func mutate(
        userId: Int?,
        entryId: Int,
        _ change: (PersonalLedgerEntry) throws -> PersonalLedgerEntry
    ) throws -> PersonalLedgerEntry {
        guard let userId else { throw Self.refusal(500, nil) }
        var rows = load(userId: userId)
        guard let index = rows.firstIndex(where: { $0.id == entryId }) else {
            // The row is not here at all, which is `resource_not_found` (§0.0.16
            // gives that code even to an entry belonging to somebody else).
            // `ledger.entry_terminal` reads as "this entry is already closed",
            // which describes a row that IS present — and the migration makes
            // this path ordinarily reachable, because a detail sheet left open
            // over an uploaded row still holds its old negative id.
            throw Self.refusal(404, "resource_not_found")
        }
        let updated = try change(rows[index])
        rows[index] = updated
        try persist(rows, userId: userId)
        return updated
    }

    private func load(userId: Int) -> [PersonalLedgerEntry] {
        guard let data = try? Data(contentsOf: fileURL(userId: userId)) else { return [] }
        return (try? JSONDecoder().decode([PersonalLedgerEntry].self, from: data)) ?? []
    }

    /// A failed write must never report success: these rows have no server copy
    /// to fall back on, so a silent failure would lose the record outright.
    private func persist(_ rows: [PersonalLedgerEntry], userId: Int) throws {
        let directory = directoryURL(userId: userId)
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(rows)
            try data.write(
                to: fileURL(userId: userId),
                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
        } catch {
            throw Self.refusal(500, nil)
        }
    }

    /// −1, then −2, … Derived from the rows themselves rather than from a
    /// stored counter, so a partially-restored or hand-edited file can never
    /// hand out an id that is already taken.
    private static func nextLocalId(in rows: [PersonalLedgerEntry]) -> Int {
        (rows.map(\.id).filter { $0 < 0 }.min() ?? 0) - 1
    }

    /// Only ever applied to rows this store authored, whose direction and
    /// status are therefore values this build knows — so reading them back
    /// through the two computed accessors cannot lose an unknown raw value.
    private static func rebuild(
        _ entry: PersonalLedgerEntry,
        counterpartyName: String? = nil,
        counterpartyPhone: String?? = .none,
        direction: LedgerDirection? = nil,
        amountMinor: Int? = nil,
        currency: String? = nil,
        settledMinor: Int? = nil,
        dueDate: String?? = .none,
        note: String?? = .none,
        status: PersonalLedgerEntry.Status? = nil
    ) -> PersonalLedgerEntry {
        PersonalLedgerEntry(
            id: entry.id,
            counterpartyName: counterpartyName ?? entry.counterpartyName,
            counterpartyPhone: counterpartyPhone ?? entry.counterpartyPhone,
            direction: direction ?? entry.direction,
            amountMinor: amountMinor ?? entry.amountMinor,
            currency: currency ?? entry.currency,
            settledMinor: settledMinor ?? entry.settledMinor,
            dueDate: dueDate ?? entry.dueDate,
            note: note ?? entry.note,
            status: status ?? entry.status,
            createdAt: entry.createdAt,
            updatedAt: timestampFormatter.string(from: Date()),
            // Carried, never re-minted: a settle or an edit is the same row, and
            // a new ref would make the migration upload it a second time.
            clientRef: entry.clientRef
        )
    }

    private static func refusal(_ status: Int, _ code: String?) -> APIError {
        .serverError(APIErrorPayload(status: status, code: code))
    }

    private func directoryURL(userId: Int) -> URL {
        rootDirectory.appendingPathComponent("\(userId)", isDirectory: true)
    }

    private func fileURL(userId: Int) -> URL {
        directoryURL(userId: userId).appendingPathComponent("entries.json")
    }
}
