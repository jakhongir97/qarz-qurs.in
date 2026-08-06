import SwiftUI

/// A medium-detent review card, not a full-height settings Form. The sheet
/// exists to confirm one item and act on it, so it leads with the amount and
/// pins its actions — the form it replaced buried Pay under eight rows.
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
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    ChatItemSummaryOverviewSection(
                        summary: summary,
                        statusText: state.statusText
                    )

                    if let detail = summary.detail {
                        ChatItemSummaryValueSection(
                            sectionTitle: "section_your_position".localized,
                            value: detail,
                            isProminent: true
                        )
                    }

                    if let meta = summary.meta {
                        ChatItemSummaryValueSection(
                            sectionTitle: "section_details".localized,
                            value: meta
                        )
                    }

                    if let footnote = provenanceFootnote {
                        Text(footnote)
                            .font(.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                    }

                    // In the scroll content rather than beside Pay and Finalize,
                    // because those live in a `safeAreaInset` that
                    // `ChatItemSummarySupport.shouldShowActions` can withhold
                    // entirely — and it withholds it on exactly the items a
                    // report is most likely to be about (anything the viewer
                    // cannot act on). App Review guideline 1.2 wants a flag the
                    // tester can find on any piece of content, not only on the
                    // ones with a button already on them.
                    ChatItemSummaryReportSection(summary: summary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xLarge)
            }
            .appBoundedScroll()
            .background(ChatBackground())
            .navigationTitle("title_review".localized)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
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
                    .appScreenGutter()
                    .padding(.vertical, AppSpacing.small)
                    .background(.bar)
                }
            }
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
                // Never present a blank alert body: an empty message reads as a
                // rendering bug rather than a failure the user can act on.
                Text(state.errorMessage ?? "error_try_again".localized)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // Gestures on the scrollable body scroll it first; the sheet only
        // resizes from the grabber/edges, so a flick through the facts never
        // snaps the sheet between detents.
        .modifier(SummarySheetContentInteractionModifier())
        .interactiveDismissDisabled(state.isSubmitting)
    }

    /// Author and time collapse into one quiet line; as separate "Created By →
    /// User" and "Created → When" rows they read like debug output.
    private var provenanceFootnote: String? {
        let parts = [summary.sender, summary.timestamp].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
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

    private struct SummarySheetContentInteractionModifier: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 16.4, *) {
                content.presentationContentInteraction(.scrolls)
            } else {
                content
            }
        }
    }

    private func triggerPay(using action: @escaping () -> Void) {
        guard let nextState = ChatItemSummarySupport.performPay(
            from: state,
            action: action
        ) else {
            return
        }

        state = nextState
    }
}
