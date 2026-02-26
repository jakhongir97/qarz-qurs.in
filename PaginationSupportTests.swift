import Foundation
import Testing
@testable import WePay

@Suite("Pagination Support")
struct PaginationSupportTests {
    @Test("appendUnique with explicit seen IDs appends only unseen items")
    func testAppendUniqueWithSeenSet() {
        var target = [
            DummyItem(id: 1),
            DummyItem(id: 2)
        ]
        var seen = Set(target.map(\.id))

        let appended = PaginationSupport.appendUnique(
            [DummyItem(id: 2), DummyItem(id: 3), DummyItem(id: 4)],
            to: &target,
            seenIDs: &seen
        )

        #expect(appended == 2)
        #expect(target.map(\.id) == [1, 2, 3, 4])
    }

    @Test("appendUnique derives seen IDs from target when set is not provided")
    func testAppendUniqueDerivedSeen() {
        var target = [
            DummyItem(id: 10),
            DummyItem(id: 20)
        ]

        let appended = PaginationSupport.appendUnique(
            [DummyItem(id: 20), DummyItem(id: 30)],
            to: &target
        )

        #expect(appended == 1)
        #expect(target.map(\.id) == [10, 20, 30])
    }

    @Test("resolveHasMore uses API pagination when available")
    func testResolveHasMoreWithPagination() {
        let pagination = APIPagination(
            currentPage: 2,
            perPage: 40,
            lastPage: 5,
            total: 150,
            from: 41,
            to: 80,
            hasMorePages: true
        )

        let hasMore = PaginationSupport.resolveHasMore(
            pagination: pagination,
            fetchedCount: 0,
            appendedCount: 0,
            page: 2,
            pageSize: 40
        )

        #expect(hasMore)
    }

    @Test("resolveHasMore stops when deduped page appends nothing without pagination")
    func testResolveHasMoreDedupedPage() {
        let hasMore = PaginationSupport.resolveHasMore(
            pagination: nil,
            fetchedCount: 40,
            appendedCount: 0,
            page: 3,
            pageSize: 40
        )

        #expect(!hasMore)
    }

    @Test("resolveHasMore falls back to page size when pagination metadata is absent")
    func testResolveHasMoreFallbackByPageSize() {
        let hasMore = PaginationSupport.resolveHasMore(
            pagination: nil,
            fetchedCount: 40,
            appendedCount: 40,
            page: 1,
            pageSize: 40
        )

        #expect(hasMore)
    }

    @Test("resolveHasMoreForBalances prioritizes total count metadata")
    func testResolveHasMoreForBalancesWithTotalCount() {
        let hasMore = PaginationSupport.resolveHasMoreForBalances(
            pagination: nil,
            totalCount: 95,
            fetchedCount: 20,
            loadedCount: 40,
            pageSize: 20
        )

        #expect(hasMore)

        let done = PaginationSupport.resolveHasMoreForBalances(
            pagination: nil,
            totalCount: 40,
            fetchedCount: 20,
            loadedCount: 40,
            pageSize: 20
        )
        #expect(!done)
    }

    @Test("resolveHasMoreForBalances falls back to page-size heuristic")
    func testResolveHasMoreForBalancesFallback() {
        let hasMore = PaginationSupport.resolveHasMoreForBalances(
            pagination: nil,
            totalCount: nil,
            fetchedCount: 20,
            loadedCount: 20,
            pageSize: 20
        )
        #expect(hasMore)

        let done = PaginationSupport.resolveHasMoreForBalances(
            pagination: nil,
            totalCount: nil,
            fetchedCount: 7,
            loadedCount: 27,
            pageSize: 20
        )
        #expect(!done)
    }
}

private struct DummyItem: Identifiable {
    let id: Int
}
