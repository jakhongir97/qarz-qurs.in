import SwiftUI

struct ChatItemSummaryOverviewSection: View {
    let summary: ChatSummaryItem
    let statusText: String

    var body: some View {
        Section("section_overview".localized) {
            ChatItemSummaryInfoRow(
                title: "row_type".localized,
                value: summary.type
            )
            ChatItemSummaryInfoRow(
                title: "row_title".localized,
                value: summary.title
            )
            ChatItemSummaryInfoRow(
                title: "row_amount".localized,
                value: summary.amount
            )

            if !statusText.isEmpty {
                ChatItemSummaryInfoRow(
                    title: "row_status".localized,
                    value: statusText
                )
            }
        }
    }
}

struct ChatItemSummaryValueSection: View {
    let sectionTitle: String
    let rowTitle: String
    let value: String

    var body: some View {
        Section(sectionTitle) {
            ChatItemSummaryInfoRow(
                title: rowTitle,
                value: value
            )
        }
    }
}

struct ChatItemSummaryActionsSection: View {
    let summary: ChatSummaryItem
    let state: ChatItemSummaryState
    let pay: (@escaping () -> Void) -> Void
    let finalize: (@escaping () async -> Bool) -> Void

    var body: some View {
        Section("section_actions".localized) {
            if state.canPay,
               let payTitle = summary.payTitle,
               let onPay = summary.onPay {
                Button(payTitle) {
                    pay(onPay)
                }
            }

            if state.canFinalize,
               let finalizeTitle = summary.finalizeTitle,
               let onFinalize = summary.onFinalize {
                Button {
                    finalize(onFinalize)
                } label: {
                    if state.isSubmitting {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("status_finalizing".localized)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    } else {
                        Text(finalizeTitle)
                    }
                }
                .disabled(state.isSubmitting)
            }
        }
    }
}

private struct ChatItemSummaryInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
