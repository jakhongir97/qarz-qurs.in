import SwiftUI

struct MoneyChatDetail {
    let text: String
    let tone: MoneyChatDetailTone
}

enum MoneyChatDetailTone {
    case positive
    case negative
    case neutral

    var color: Color {
        switch self {
        case .positive: return AppColors.success
        case .negative: return AppColors.error
        case .neutral: return .secondary
        }
    }
}

struct ChatSummaryItem: Identifiable {
    let id: String
    let type: String
    let title: String
    let amount: String
    let status: String?
    let canFinalize: Bool
    let finalizeTitle: String?
    let finalizedStatusText: String?
    let onFinalize: (() async -> Bool)?
    let canPay: Bool
    let payTitle: String?
    let onPay: (() -> Void)?
    let detail: String?
    let meta: String?
    let sender: String?
    let timestamp: String?
}

extension ChatSummaryItem {
    init(
        presentation: MoneyChatItemPresentation,
        onFinalize: (() async -> Bool)?,
        onPay: (() -> Void)?
    ) {
        self.init(
            id: presentation.id,
            type: presentation.type,
            title: presentation.title,
            amount: presentation.amount,
            status: presentation.status,
            canFinalize: presentation.canFinalize,
            finalizeTitle: presentation.finalizeTitle,
            finalizedStatusText: presentation.finalizedStatusText,
            onFinalize: onFinalize,
            canPay: presentation.canPay,
            payTitle: presentation.payTitle,
            onPay: onPay,
            detail: presentation.detail?.text,
            meta: presentation.meta,
            sender: presentation.sender,
            timestamp: presentation.timestamp
        )
    }
}

struct ChatItemSummarySheet: View {
    let summary: ChatSummaryItem
    @Environment(\.dismiss) private var dismiss
    @State private var statusText: String
    @State private var canFinalize: Bool
    @State private var canPay: Bool
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var hasTriggeredPay = false

    init(summary: ChatSummaryItem) {
        self.summary = summary
        _statusText = State(initialValue: summary.status ?? "")
        _canFinalize = State(initialValue: summary.canFinalize)
        _canPay = State(initialValue: summary.canPay)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("section_overview".localized) {
                    infoRow(title: "row_type".localized, value: summary.type)
                    infoRow(title: "row_title".localized, value: summary.title)
                    infoRow(title: "row_amount".localized, value: summary.amount)
                    if !statusText.isEmpty {
                        infoRow(title: "row_status".localized, value: statusText)
                    }
                }

                if let detail = summary.detail {
                    Section("section_your_position".localized) {
                        infoRow(title: "row_result".localized, value: detail)
                    }
                }

                if let meta = summary.meta {
                    Section("section_details".localized) {
                        infoRow(title: "row_info".localized, value: meta)
                    }
                }

                if let sender = summary.sender {
                    Section("section_created_by".localized) {
                        infoRow(title: "row_user".localized, value: sender)
                    }
                }

                if let timestamp = summary.timestamp {
                    Section("section_created".localized) {
                        infoRow(title: "row_when".localized, value: timestamp)
                    }
                }

                if canPay || (canFinalize && summary.finalizeTitle != nil && summary.onFinalize != nil) {
                    Section("section_actions".localized) {
                        if canPay, let payTitle = summary.payTitle, let onPay = summary.onPay {
                            Button(payTitle) {
                                pay(using: onPay)
                            }
                        }

                        if canFinalize, let finalizeTitle = summary.finalizeTitle, let onFinalize = summary.onFinalize {
                            Button {
                                Task { await finalize(using: onFinalize) }
                            } label: {
                                if isSubmitting {
                                    HStack {
                                        Spacer()
                                        ProgressView()
                                        Spacer()
                                    }
                                } else {
                                    Text(finalizeTitle)
                                }
                            }
                            .disabled(isSubmitting)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChatBackground())
            .navigationTitle("title_review".localized)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("button_done".localized) { dismiss() }
                }
            }
            .alert("alert_finalize_error".localized, isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("button_ok".localized, role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func finalize(using action: @escaping () async -> Bool) async {
        guard !isSubmitting else { return }
        isSubmitting = true
        let success = await action()
        isSubmitting = false
        if success {
            if let finalizedText = summary.finalizedStatusText {
                statusText = finalizedText
            }
            canFinalize = false
        } else {
            errorMessage = "error_try_again".localized
        }
    }

    private func pay(using action: @escaping () -> Void) {
        guard !hasTriggeredPay else { return }
        hasTriggeredPay = true
        canPay = false
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            action()
        }
    }

    @ViewBuilder
    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
