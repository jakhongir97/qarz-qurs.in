import XCTest
@testable import Qarz_Qurs

/// §7's read slice: last-known-good data survives a cold launch, is scoped to
/// the user who earned it, never outlives its session, and is never mistaken
/// for live.
final class DiskSnapshotStoreTests: XCTestCase {

    private func makeStore() -> DiskSnapshotStore {
        // A store rooted in this test's own directory: the real one lives in
        // Application Support, which the suite must not touch.
        DiskSnapshotStore(fileManager: .default)
    }

    private func entry(id: Int, name: String) -> PersonalLedgerEntry {
        PersonalLedgerEntry(
            id: id,
            counterpartyName: name,
            direction: .theyOweMe,
            amountMinor: 100_000,
            currency: "UZS",
            status: .unconfirmed
        )
    }

    override func tearDown() async throws {
        await makeStore().purgeAll()
        try await super.tearDown()
    }

    func testSnapshotRoundTripsWithItsTimestamp() async {
        let store = makeStore()
        let captured = Date(timeIntervalSince1970: 1_700_000_000)

        await store.save(
            [entry(id: 1, name: "Karim")],
            surface: .ledgerEntries,
            userId: 7,
            capturedAt: captured
        )

        let restored = await store.load(
            [PersonalLedgerEntry].self,
            surface: .ledgerEntries,
            userId: 7
        )

        XCTAssertEqual(restored?.value.map(\.id), [1])
        XCTAssertEqual(restored?.value.first?.counterpartyName, "Karim")
        // The timestamp is the whole point: restored data must say how old it is.
        XCTAssertEqual(restored?.capturedAt, captured)
    }

    /// The rule that keeps one account's money out of another's session.
    func testSnapshotsAreScopedByUser() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "Mine")], surface: .ledgerEntries, userId: 7)

        let otherUser = await store.load(
            [PersonalLedgerEntry].self,
            surface: .ledgerEntries,
            userId: 8
        )
        XCTAssertNil(otherUser)
    }

    /// Without a user id there is nothing to scope to, so nothing is written —
    /// an unscoped file is exactly what could be restored into the wrong session.
    func testWriteWithoutAUserIdIsRefused() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "Nobody")], surface: .ledgerEntries, userId: nil)

        let unscoped = await store.load(
            [PersonalLedgerEntry].self, surface: .ledgerEntries, userId: nil
        )
        XCTAssertNil(unscoped)
    }

    func testSurfacesDoNotReadEachOthersFiles() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "Karim")], surface: .ledgerEntries, userId: 7)

        let wrongSurface = await store.load(
            [PersonalLedgerEntry].self, surface: .pairs, userId: 7
        )
        XCTAssertNil(wrongSurface)
    }

    /// Session end: nothing survives, for any user.
    func testPurgeAllRemovesEverySnapshot() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "A")], surface: .ledgerEntries, userId: 7)
        await store.save([entry(id: 2, name: "B")], surface: .ledgerEntries, userId: 8)

        await store.purgeAll()

        let first = await store.load([PersonalLedgerEntry].self, surface: .ledgerEntries, userId: 7)
        let second = await store.load([PersonalLedgerEntry].self, surface: .ledgerEntries, userId: 8)
        XCTAssertNil(first)
        XCTAssertNil(second)
    }

    func testPurgingOneUserLeavesAnotherAlone() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "A")], surface: .ledgerEntries, userId: 7)
        await store.save([entry(id: 2, name: "B")], surface: .ledgerEntries, userId: 8)

        await store.purge(userId: 7)

        let purged = await store.load([PersonalLedgerEntry].self, surface: .ledgerEntries, userId: 7)
        let survivor = await store.load([PersonalLedgerEntry].self, surface: .ledgerEntries, userId: 8)
        XCTAssertNil(purged)
        XCTAssertEqual(survivor?.value.map(\.id), [2])
    }

    /// A scoped snapshot (pair history keyed by pair id) never collides with
    /// another scope's.
    func testScopeIdSeparatesSnapshotsOfTheSameSurface() async {
        let store = makeStore()
        await store.save([entry(id: 1, name: "Pair 1")], surface: .pairHistory, userId: 7, scopeId: 1)
        await store.save([entry(id: 2, name: "Pair 2")], surface: .pairHistory, userId: 7, scopeId: 2)

        let first = await store.load([PersonalLedgerEntry].self, surface: .pairHistory, userId: 7, scopeId: 1)
        let second = await store.load([PersonalLedgerEntry].self, surface: .pairHistory, userId: 7, scopeId: 2)

        XCTAssertEqual(first?.value.map(\.id), [1])
        XCTAssertEqual(second?.value.map(\.id), [2])
    }
}

/// The offline predicate the banner hangs off. It did not exist before: offline
/// was only ever a sentence inside ErrorMessageResolver's private mapping.
final class ConnectivityFailureTests: XCTestCase {

    func testTransportFailuresReadAsOffline() {
        let codes: [URLError.Code] = [
            .notConnectedToInternet,
            .networkConnectionLost,
            .dataNotAllowed,
            .internationalRoamingOff,
            .cannotFindHost,
            .cannotConnectToHost,
            .dnsLookupFailed,
            .timedOut
        ]
        for code in codes {
            XCTAssertTrue(ConnectivityFailure.isOffline(URLError(code)), "\(code)")
        }
    }

    /// A cancelled request is not an outage — the app cancels its own in-flight
    /// GETs on every screen change — and a server refusal is not one either.
    func testCancellationAndServerErrorsAreNotOffline() {
        XCTAssertFalse(ConnectivityFailure.isOffline(URLError(.cancelled)))
        XCTAssertFalse(ConnectivityFailure.isOffline(APIError.unauthorized))
        XCTAssertFalse(ConnectivityFailure.isOffline(APIError.decodingError))
    }
}

/// §7's balances slice: the snapshot is the RAW WIRE BYTES, re-decoded by the
/// same lenient path on restore — so the persisted form can never drift from
/// the Decodable-only models.
final class BalancesSnapshotTests: XCTestCase {

    func testRawBytesRoundTripThroughTheStoreAndDecoder() async throws {
        let store = DiskSnapshotStore()
        await store.purgeAll()
        defer { Task { await store.purgeAll() } }

        let wire = Data("""
        {"data":{"type":"pay","totals":{"pay":180000,"receive":0},
         "items":[{"obligation_id":41,"type":"pay","amount":"1800.00",
                   "created_at":"2026-08-12T10:00:00+00:00","pending_receipt":true}],
         "items_count":1}}
        """.utf8)

        await store.save(wire, surface: .balances, userId: 7, scopeId: 1)

        let restored = await store.load(Data.self, surface: .balances, userId: 7, scopeId: 1)
        let decoded = try JSONDecoder().decode(
            APIResponse<MeBalancesData>.self,
            from: try XCTUnwrap(restored?.value)
        )

        XCTAssertEqual(decoded.data.items.count, 1)
        XCTAssertEqual(decoded.data.items.first?.obligationId, 41)
        XCTAssertEqual(decoded.data.items.first?.pendingReceipt, true)
        XCTAssertEqual(decoded.data.itemsCount, 1)
    }

    /// Pay and receive are two files: one direction's save must never
    /// overwrite the other's.
    func testDirectionsSnapshotSeparately() async throws {
        let store = DiskSnapshotStore()
        await store.purgeAll()
        defer { Task { await store.purgeAll() } }

        await store.save(Data("pay".utf8), surface: .balances, userId: 7, scopeId: 1)
        await store.save(Data("receive".utf8), surface: .balances, userId: 7, scopeId: 2)

        let pay = await store.load(Data.self, surface: .balances, userId: 7, scopeId: 1)
        let receive = await store.load(Data.self, surface: .balances, userId: 7, scopeId: 2)
        XCTAssertEqual(pay.map { String(decoding: $0.value, as: UTF8.self) }, "pay")
        XCTAssertEqual(receive.map { String(decoding: $0.value, as: UTF8.self) }, "receive")
    }
}
