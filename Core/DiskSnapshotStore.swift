import Foundation

/// Last-known-good JSON snapshots of the read surfaces, so a phone with no
/// signal opens on the ledger it had instead of on spinners and error banners
/// (spec §7, read slice).
///
/// Deliberately an actor writing plain files behind the existing in-memory
/// caches: the app already has session-fenced memory caches for every surface,
/// and this only extends their lifetime across a cold launch. Nothing here is
/// ever rendered as live data — `SnapshotEnvelope` carries the capture time and
/// the surfaces show the "offlayn — oxirgi holat" banner with it.
///
/// Two rules the file layout enforces rather than documents:
/// 1. **Scoped by user id.** A snapshot lives under `Snapshots/<userId>/`, so a
///    restore can never hand one account's money to another. The write refuses
///    outright when no user id is known.
/// 2. **Purged on session end.** `purgeAll()` runs from the same choke point
///    that clears every other session-scoped cache. The Keychain-PII lesson:
///    no data outlives its session's right to exist.
///
/// File protection is `.completeUntilFirstUserAuthentication` — readable after
/// a reboot's first unlock (so a background refresh can still restore), never
/// on a device that has not been unlocked at all.
actor DiskSnapshotStore {
    static let shared = DiskSnapshotStore()

    /// One case per cached read surface. The raw value is the file name, so a
    /// renamed case orphans its old file rather than silently reading another
    /// surface's rows.
    enum Surface: String {
        case balances
        case pairs
        case groups
        case ledgerEntries = "ledger-entries"
        case pairHistory = "pair-history"
        case agreements
    }

    /// What was captured, and when. The timestamp is the whole reason the
    /// envelope exists: restored data must always be able to say how old it is.
    struct SnapshotEnvelope<Value: Codable>: Codable {
        let capturedAt: Date
        let value: Value
    }

    private let fileManager: FileManager
    private let rootDirectory: URL

    /// - Parameter rootDirectory: overrides where snapshots live. Only tests
    ///   pass it: sharing one Application Support tree meant a store built in
    ///   one test restored the previous test's rows through `attachSession`,
    ///   which is a false pass waiting to happen and was a real one.
    init(fileManager: FileManager = .default, rootDirectory: URL? = nil) {
        self.fileManager = fileManager
        if let rootDirectory {
            self.rootDirectory = rootDirectory
            return
        }
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.rootDirectory = base.appendingPathComponent("Snapshots", isDirectory: true)
    }

    // MARK: - Writes

    /// Persists one surface for one user. Silently no-ops without a user id:
    /// an unscoped snapshot is exactly the file that could later be restored
    /// into the wrong session.
    func save<Value: Codable>(
        _ value: Value,
        surface: Surface,
        userId: Int?,
        scopeId: Int? = nil,
        capturedAt: Date = Date()
    ) async {
        guard let userId else { return }
        let envelope = SnapshotEnvelope(capturedAt: capturedAt, value: value)
        guard let data = try? JSONEncoder().encode(envelope) else { return }

        let directory = directoryURL(userId: userId)
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(
                to: fileURL(userId: userId, surface: surface, scopeId: scopeId),
                options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
        } catch {
            // A snapshot is an optimisation, never a requirement: a failed
            // write must not surface anywhere or fail the read it rode along
            // with.
#if DEBUG
            print("DiskSnapshotStore write failed for \(surface.rawValue): \(error)")
#endif
        }
    }

    // MARK: - Reads

    func load<Value: Codable>(
        _ type: Value.Type,
        surface: Surface,
        userId: Int?,
        scopeId: Int? = nil
    ) async -> SnapshotEnvelope<Value>? {
        guard let userId else { return nil }
        let url = fileURL(userId: userId, surface: surface, scopeId: scopeId)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SnapshotEnvelope<Value>.self, from: data)
    }

    // MARK: - Purge

    /// Session end and account switch. Removes every user's snapshots, not just
    /// the current one: at the moment this runs the token is already gone, so
    /// "the current user" is no longer knowable — and leaving another account's
    /// file behind is exactly the leak this store must not have.
    func purgeAll() {
        try? fileManager.removeItem(at: rootDirectory)
    }

    func purge(userId: Int) {
        try? fileManager.removeItem(at: directoryURL(userId: userId))
    }

    // MARK: - Paths

    private func directoryURL(userId: Int) -> URL {
        rootDirectory.appendingPathComponent("\(userId)", isDirectory: true)
    }

    private func fileURL(userId: Int, surface: Surface, scopeId: Int?) -> URL {
        let name = scopeId.map { "\(surface.rawValue)-\($0)" } ?? surface.rawValue
        return directoryURL(userId: userId).appendingPathComponent("\(name).json")
    }
}

/// Whether a thrown error means "this device has no usable connection".
///
/// The app had no proactive reachability and no public predicate for this —
/// offline was only ever diagnosed inside `ErrorMessageResolver`'s private
/// transport mapping, which produces a sentence rather than an answer. The
/// offline banner needs the answer.
enum ConnectivityFailure {
    static func isOffline(_ error: Error) -> Bool {
        guard let urlError = error as? URLError else { return false }
        switch urlError.code {
        case .notConnectedToInternet,
             .networkConnectionLost,
             .dataNotAllowed,
             .internationalRoamingOff,
             .cannotFindHost,
             .cannotConnectToHost,
             .dnsLookupFailed,
             .timedOut:
            return true
        default:
            return false
        }
    }
}
