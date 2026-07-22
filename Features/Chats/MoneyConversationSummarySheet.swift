import SwiftUI

struct ChatItemSummarySheet: View {
    @Environment(\.dismiss) private var dismiss

    let summary: ChatSummaryItem
    @State private var state: ChatItemSummaryState

    init(summary: ChatSummaryItem) {
        self.summary = summary
        _state = State(initialValue: ChatItemSummaryState(summary: summary))
    }

    var body: some View {
        NavigationStack {
            Form {
                ChatItemSummaryOverviewSection(
                    summary: summary,
                    statusText: state.statusText
                )

                if let detail = summary.detail {
                    ChatItemSummaryValueSection(
                        sectionTitle: "section_your_position".localized,
                        rowTitle: "row_result".localized,
                        value: detail
                    )
                }

                if let meta = summary.meta {
                    ChatItemSummaryValueSection(
                        sectionTitle: "section_details".localized,
                        rowTitle: "row_info".localized,
                        value: meta
                    )
                }

                if let sender = summary.sender {
                    ChatItemSummaryValueSection(
                        sectionTitle: "section_created_by".localized,
                        rowTitle: "row_user".localized,
                        value: sender
                    )
                }

                if let timestamp = summary.timestamp {
                    ChatItemSummaryValueSection(
                        sectionTitle: "section_created".localized,
                        rowTitle: "row_when".localized,
                        value: timestamp
                    )
                }

                if ChatItemSummarySupport.shouldShowActions(
                    summary: summary,
                    state: state
                ) {
                    ChatItemSummaryActionsSection(
                        summary: summary,
                        state: state,
                        pay: triggerPay,
                        finalize: triggerFinalize
                    )
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChatBackground())
            .navigationTitle("title_review".localized)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("button_done".localized, action: close)
                        .disabled(state.isSubmitting)
                }
            }
            .alert(
                "alert_finalize_error".localized,
                isPresented: Binding(
                    get: { state.errorMessage != nil },
                    set: { if !$0 { state.errorMessage = nil } }
                )
            ) {
                Button("button_ok".localized, role: .cancel) {}
            } message: {
                Text(state.errorMessage ?? "")
            }
        }
        .interactiveDismissDisabled(state.isSubmitting)
    }

    private func close() {
        dismiss()
    }

    private func triggerFinalize(using action: @escaping () async -> Bool) {
        guard let nextState = ChatItemSummarySupport.prepareFinalize(from: state) else {
            return
        }

        state = nextState

        Task { @MainActor in
            let success = await action()
            state = ChatItemSummarySupport.completeFinalize(
                from: state,
                success: success,
                finalizedStatusText: summary.finalizedStatusText,
                errorText: summary.finalizeErrorMessage?() ?? "error_try_again".localized
            )
            if success {
                dismiss()
            }
        }
    }

    private func triggerPay(using action: @escaping () -> Void) {
        guard let nextState = ChatItemSummarySupport.performPay(
            from: state,
            dismiss: close,
            schedule: ChatItemSummarySupport.schedulePayAction,
            action: action
        ) else {
            return
        }

        state = nextState
    }
}
