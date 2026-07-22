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
        case .positive:
            return AppColors.success
        case .negative:
            return AppColors.error
        case .neutral:
            return .secondary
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
    let finalizeErrorMessage: (() -> String?)?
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
        finalizeErrorMessage: (() -> String?)? = nil,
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
            finalizeErrorMessage: finalizeErrorMessage,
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

struct ChatItemSummaryState {
    var statusText: String
    var canFinalize: Bool
    var canPay: Bool
    var isSubmitting = false
    var errorMessage: String?
    var hasTriggeredPay = false

    init(summary: ChatSummaryItem) {
        statusText = summary.status ?? ""
        canFinalize = summary.canFinalize
        canPay = summary.canPay
    }
}

enum ChatItemSummarySupport {
    static func shouldShowActions(
        summary: ChatSummaryItem,
        state: ChatItemSummaryState
    ) -> Bool {
        canFinalize(summary: summary, state: state)
            || canPay(summary: summary, state: state)
    }

    static func prepareFinalize(
        from state: ChatItemSummaryState
    ) -> ChatItemSummaryState? {
        guard !state.isSubmitting else {
            return nil
        }

        var nextState = state
        nextState.isSubmitting = true
        nextState.errorMessage = nil
        return nextState
    }

    static func completeFinalize(
        from state: ChatItemSummaryState,
        success: Bool,
        finalizedStatusText: String?,
        errorText: String
    ) -> ChatItemSummaryState {
        var nextState = state
        nextState.isSubmitting = false

        if success {
            if let finalizedStatusText {
                nextState.statusText = finalizedStatusText
            }
            nextState.canFinalize = false
            nextState.errorMessage = nil
        } else {
            nextState.errorMessage = errorText
        }

        return nextState
    }

    static func performPay(
        from state: ChatItemSummaryState,
        dismiss: () -> Void,
        schedule: (@escaping () -> Void) -> Void,
        action: @escaping () -> Void
    ) -> ChatItemSummaryState? {
        guard !state.hasTriggeredPay else {
            return nil
        }

        var nextState = state
        nextState.hasTriggeredPay = true
        nextState.canPay = false

        dismiss()
        schedule(action)
        return nextState
    }

    static func schedulePayAction(_ action: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: action)
    }

    private static func canFinalize(
        summary: ChatSummaryItem,
        state: ChatItemSummaryState
    ) -> Bool {
        state.canFinalize
            && summary.finalizeTitle != nil
            && summary.onFinalize != nil
    }

    private static func canPay(
        summary: ChatSummaryItem,
        state: ChatItemSummaryState
    ) -> Bool {
        state.canPay
            && summary.payTitle != nil
            && summary.onPay != nil
    }
}
