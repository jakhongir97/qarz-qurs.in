import Foundation
import Testing
@testable import Qarz_Qurs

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

    @Test("collectAllPages iterates until API pagination says no more pages")
    func testCollectAllPagesWithPaginationMetadata() async throws {
        let pages: [Int: PaginationSupport.Page<DummyItem>] = [
            1: PaginationSupport.Page(
                items: [DummyItem(id: 1), DummyItem(id: 2)],
                pagination: pagination(current: 1, last: 3, hasMore: true)
            ),
            2: PaginationSupport.Page(
                items: [DummyItem(id: 3)],
                pagination: pagination(current: 2, last: 3, hasMore: false)
            )
        ]
        var requestedPages: [Int] = []

        let merged = try await PaginationSupport.collectAllPages(pageSize: 20, maxPages: 10) { page, _ in
            requestedPages.append(page)
            guard let payload = pages[page] else {
                throw DummyPageError.missingPage
            }
            return payload
        }

        #expect(requestedPages == [1, 2])
        #expect(merged.map(\.id) == [1, 2, 3])
    }

    @Test("collectAllPages honors total count metadata and deduplicates items")
    func testCollectAllPagesWithTotalCount() async throws {
        let pages: [Int: PaginationSupport.Page<DummyItem>] = [
            1: PaginationSupport.Page(
                items: [DummyItem(id: 11), DummyItem(id: 12)],
                totalCount: 3
            ),
            2: PaginationSupport.Page(
                items: [DummyItem(id: 12), DummyItem(id: 13)],
                totalCount: 3
            ),
            3: PaginationSupport.Page(
                items: [DummyItem(id: 14)],
                totalCount: 3
            )
        ]
        var requestedPages: [Int] = []

        let merged = try await PaginationSupport.collectAllPages(pageSize: 2, maxPages: 10) { page, _ in
            requestedPages.append(page)
            guard let payload = pages[page] else {
                throw DummyPageError.missingPage
            }
            return payload
        }

        #expect(requestedPages == [1, 2])
        #expect(merged.map(\.id) == [11, 12, 13])
    }

    @Test("collectAllPages stops on duplicate-only page without metadata")
    func testCollectAllPagesStopsOnDuplicateOnlyPage() async throws {
        let pages: [Int: PaginationSupport.Page<DummyItem>] = [
            1: PaginationSupport.Page(items: [DummyItem(id: 21), DummyItem(id: 22)]),
            2: PaginationSupport.Page(items: [DummyItem(id: 21), DummyItem(id: 22)]),
            3: PaginationSupport.Page(items: [DummyItem(id: 23), DummyItem(id: 24)])
        ]
        var requestedPages: [Int] = []

        let merged = try await PaginationSupport.collectAllPages(pageSize: 2, maxPages: 10) { page, _ in
            requestedPages.append(page)
            guard let payload = pages[page] else {
                throw DummyPageError.missingPage
            }
            return payload
        }

        #expect(requestedPages == [1, 2])
        #expect(merged.map(\.id) == [21, 22])
    }
}

private struct DummyItem: Identifiable {
    let id: Int
}

private enum DummyPageError: Error {
    case missingPage
}

private func pagination(current: Int, last: Int, hasMore: Bool) -> APIPagination {
    APIPagination(
        currentPage: current,
        perPage: 20,
        lastPage: last,
        total: nil,
        from: nil,
        to: nil,
        hasMorePages: hasMore
    )
}
