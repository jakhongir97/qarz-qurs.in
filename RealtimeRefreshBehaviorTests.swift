import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Realtime Refresh Routing and Debounce")
@MainActor
struct RealtimeRefreshBehaviorTests {
    @Test("Group realtime plan maps known entity types")
    func testGroupRealtimePlanMapping() {
        #expect(GroupDetailViewModel.refreshPlan(for: "expense") == .partial([.scopeSnapshot, .expenses]))
        #expect(GroupDetailViewModel.refreshPlan(for: "debt") == .partial([.scopeSnapshot, .debts]))
        #expect(GroupDetailViewModel.refreshPlan(for: "expense_bundle") == .partial([.scopeSnapshot, .bundles]))
        #expect(GroupDetailViewModel.refreshPlan(for: "group_member") == .partial([.scopeSnapshot, .members]))
        #expect(GroupDetailViewModel.refreshPlan(for: "group") == .partial([.scopeSnapshot, .members]))
    }

    @Test("Group realtime plan falls back for unknown entities")
    func testGroupRealtimePlanFallback() {
        #expect(GroupDetailViewModel.refreshPlan(for: "something_else") == .fullReload)
        #expect(GroupDetailViewModel.refreshPlan(for: nil) == .fullReload)
        #expect(GroupDetailViewModel.refreshPlan(for: "") == .fullReload)
    }

    @Test("Pair realtime plan maps known entity types")
    func testPairRealtimePlanMapping() {
        #expect(PairDetailViewModel.refreshPlan(for: "expense") == .partial([.scopeSnapshot, .expenses, .dueSummary]))
        #expect(PairDetailViewModel.refreshPlan(for: "debt") == .partial([.scopeSnapshot, .debts, .dueSummary]))
        #expect(PairDetailViewModel.refreshPlan(for: "payment") == .partial([.scopeSnapshot, .dueSummary]))
        #expect(PairDetailViewModel.refreshPlan(for: "obligation") == .partial([.scopeSnapshot, .dueSummary]))
        #expect(PairDetailViewModel.refreshPlan(for: "pair") == .partial([.scopeSnapshot, .dueSummary]))
    }

    @Test("Pair realtime plan falls back for unknown entities")
    func testPairRealtimePlanFallback() {
        #expect(PairDetailViewModel.refreshPlan(for: "something_else") == .fullReload)
        #expect(PairDetailViewModel.refreshPlan(for: nil) == .fullReload)
        #expect(PairDetailViewModel.refreshPlan(for: "") == .fullReload)
    }

    @Test("Chat list realtime target maps known scope types")
    func testChatListRealtimeTargetMapping() {
        #expect(
            RealtimeRefreshSupport.chatListRefreshTarget(
                for: ScopeUpdatedEvent(scopeType: .pair, scopeId: 1, entityType: "payment")
            ) == .pairs
        )
        #expect(
            RealtimeRefreshSupport.chatListRefreshTarget(
                for: ScopeUpdatedEvent(scopeType: .group, scopeId: 2, entityType: "expense")
            ) == .groups
        )
    }

    @Test("Chat list realtime target falls back to all lists")
    func testChatListRealtimeTargetFallback() {
        #expect(RealtimeRefreshSupport.chatListRefreshTarget(for: nil) == .all)
        #expect(
            RealtimeRefreshSupport.chatListRefreshTarget(
                for: ScopeUpdatedEvent(scopeType: nil, scopeId: 3, entityType: "expense")
            ) == .all
        )
    }

    @Test("Group realtime debounce coalesces rapid events")
    func testGroupRealtimeDebounceCoalesces() async throws {
        let groupId = 90_001
        let viewModel = GroupDetailViewModel(
            groupId: groupId,
            realtimeRefreshDebounceNanoseconds: 40_000_000
        )
        var capturedEntityTypes: [String] = []
        viewModel.onRealtimeRefreshOverride = { event in
            capturedEntityTypes.append(event.entityType ?? "")
        }

        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .group, scopeId: groupId, entityType: "expense")
        )
        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .group, scopeId: groupId, entityType: "debt")
        )
        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .group, scopeId: groupId, entityType: "bundle")
        )

        try await Task.sleep(nanoseconds: 180_000_000)

        #expect(capturedEntityTypes.count == 1)
        #expect(capturedEntityTypes.first == "bundle")
    }

    @Test("Pair realtime debounce coalesces rapid events")
    func testPairRealtimeDebounceCoalesces() async throws {
        let pairId = 90_002
        let viewModel = PairDetailViewModel(
            pairId: pairId,
            realtimeRefreshDebounceNanoseconds: 40_000_000
        )
        var capturedEntityTypes: [String] = []
        viewModel.onRealtimeRefreshOverride = { event in
            capturedEntityTypes.append(event.entityType ?? "")
        }

        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .pair, scopeId: pairId, entityType: "expense")
        )
        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .pair, scopeId: pairId, entityType: "debt")
        )
        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: ScopeUpdatedEvent(scopeType: .pair, scopeId: pairId, entityType: "payment")
        )

        try await Task.sleep(nanoseconds: 180_000_000)

        #expect(capturedEntityTypes.count == 1)
        #expect(capturedEntityTypes.first == "payment")
    }
}
