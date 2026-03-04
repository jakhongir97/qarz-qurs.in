import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Realtime Refresh Routing and Debounce")
@MainActor
struct RealtimeRefreshBehaviorTests {
    @Test("Group realtime plan maps known entity types")
    func testGroupRealtimePlanMapping() {
        #expect(GroupDetailViewModel.refreshPlan(for: "expense") == .groupAndExpenses)
        #expect(GroupDetailViewModel.refreshPlan(for: "debt") == .groupAndDebts)
        #expect(GroupDetailViewModel.refreshPlan(for: "expense_bundle") == .groupAndBundles)
        #expect(GroupDetailViewModel.refreshPlan(for: "group_member") == .groupAndMembers)
        #expect(GroupDetailViewModel.refreshPlan(for: "group") == .groupAndMembers)
    }

    @Test("Group realtime plan falls back for unknown entities")
    func testGroupRealtimePlanFallback() {
        #expect(GroupDetailViewModel.refreshPlan(for: "something_else") == .fullReload)
        #expect(GroupDetailViewModel.refreshPlan(for: nil) == .fullReload)
        #expect(GroupDetailViewModel.refreshPlan(for: "") == .fullReload)
    }

    @Test("Pair realtime plan maps known entity types")
    func testPairRealtimePlanMapping() {
        #expect(PairDetailViewModel.refreshPlan(for: "expense") == .pairExpensesDue)
        #expect(PairDetailViewModel.refreshPlan(for: "debt") == .pairDebtsDue)
        #expect(PairDetailViewModel.refreshPlan(for: "payment") == .pairAndDue)
        #expect(PairDetailViewModel.refreshPlan(for: "obligation") == .pairAndDue)
        #expect(PairDetailViewModel.refreshPlan(for: "pair") == .pairAndDue)
    }

    @Test("Pair realtime plan falls back for unknown entities")
    func testPairRealtimePlanFallback() {
        #expect(PairDetailViewModel.refreshPlan(for: "something_else") == .fullReload)
        #expect(PairDetailViewModel.refreshPlan(for: nil) == .fullReload)
        #expect(PairDetailViewModel.refreshPlan(for: "") == .fullReload)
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
