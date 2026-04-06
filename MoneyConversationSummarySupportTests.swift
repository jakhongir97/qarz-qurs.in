import Testing
@testable import Qarz_Qurs

@Suite("Money Conversation Summary Support")
struct MoneyConversationSummarySupportTests {
    @Test("summary state bootstraps from summary fields")
    func testStateBootstrap() {
        let summary = makeSummary(
            status: "DRAFT",
            canFinalize: true,
            canPay: true
        )

        let state = ChatItemSummaryState(summary: summary)

        #expect(state.statusText == "DRAFT")
        #expect(state.canFinalize == true)
        #expect(state.canPay == true)
        #expect(state.isSubmitting == false)
        #expect(state.errorMessage == nil)
        #expect(state.hasTriggeredPay == false)
    }

    @Test("action visibility requires active state and backing callbacks")
    func testShouldShowActions() {
        let actionable = makeSummary(
            status: "ACTIVE",
            canFinalize: true,
            canPay: false,
            onFinalize: { true }
        )
        let noHandler = makeSummary(
            status: "ACTIVE",
            canFinalize: true,
            canPay: false,
            onFinalize: nil
        )

        #expect(
            ChatItemSummarySupport.shouldShowActions(
                summary: actionable,
                state: ChatItemSummaryState(summary: actionable)
            ) == true
        )
        #expect(
            ChatItemSummarySupport.shouldShowActions(
                summary: noHandler,
                state: ChatItemSummaryState(summary: noHandler)
            ) == false
        )
    }

    @Test("finalize transitions set submitting state and apply success status")
    func testFinalizeSuccessTransition() {
        let summary = makeSummary(
            status: "DRAFT",
            canFinalize: true,
            canPay: false
        )
        let prepared = ChatItemSummarySupport.prepareFinalize(
            from: ChatItemSummaryState(summary: summary)
        )

        #expect(prepared?.isSubmitting == true)
        #expect(prepared?.errorMessage == nil)

        let completed = ChatItemSummarySupport.completeFinalize(
            from: prepared!,
            success: true,
            finalizedStatusText: "FINALIZED",
            errorText: "Try again"
        )

        #expect(completed.isSubmitting == false)
        #expect(completed.canFinalize == false)
        #expect(completed.statusText == "FINALIZED")
        #expect(completed.errorMessage == nil)
    }

    @Test("finalize failure keeps action available and exposes error")
    func testFinalizeFailureTransition() {
        let summary = makeSummary(
            status: "DRAFT",
            canFinalize: true,
            canPay: false
        )
        let prepared = ChatItemSummarySupport.prepareFinalize(
            from: ChatItemSummaryState(summary: summary)
        )!

        let completed = ChatItemSummarySupport.completeFinalize(
            from: prepared,
            success: false,
            finalizedStatusText: "FINALIZED",
            errorText: "Try again"
        )

        #expect(completed.isSubmitting == false)
        #expect(completed.canFinalize == true)
        #expect(completed.statusText == "DRAFT")
        #expect(completed.errorMessage == "Try again")
    }

    @Test("pay transition dismisses once, disables pay, and ignores repeats")
    func testPerformPayTransition() {
        let summary = makeSummary(
            status: "ACTIVE",
            canFinalize: false,
            canPay: true,
            onPay: {}
        )
        let state = ChatItemSummaryState(summary: summary)
        var events: [String] = []

        let first = ChatItemSummarySupport.performPay(
            from: state,
            dismiss: { events.append("dismiss") },
            schedule: { action in
                events.append("schedule")
                action()
            },
            action: { events.append("pay") }
        )

        #expect(first?.canPay == false)
        #expect(first?.hasTriggeredPay == true)
        #expect(events == ["dismiss", "schedule", "pay"])

        let second = ChatItemSummarySupport.performPay(
            from: first!,
            dismiss: { events.append("dismiss-2") },
            schedule: { action in
                events.append("schedule-2")
                action()
            },
            action: { events.append("pay-2") }
        )

        #expect(second == nil)
        #expect(events == ["dismiss", "schedule", "pay"])
    }

    private func makeSummary(
        status: String?,
        canFinalize: Bool,
        canPay: Bool,
        onFinalize: (() async -> Bool)? = { true },
        onPay: (() -> Void)? = nil
    ) -> ChatSummaryItem {
        ChatSummaryItem(
            id: "summary-1",
            type: "Expense",
            title: "Dinner",
            amount: "$25.00",
            status: status,
            canFinalize: canFinalize,
            finalizeTitle: canFinalize ? "Finalize" : nil,
            finalizedStatusText: "FINALIZED",
            onFinalize: onFinalize,
            canPay: canPay,
            payTitle: canPay ? "Pay" : nil,
            onPay: onPay,
            detail: "You are owed",
            meta: "Split equally",
            sender: "Ali",
            timestamp: "Today"
        )
    }
}
