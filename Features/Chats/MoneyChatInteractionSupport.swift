import SwiftUI

extension MoneyChatPresentationSupport {
    static func interactiveSummary<Request>(
        presentation: MoneyChatItemPresentation,
        performFinalize: @escaping () async -> Bool,
        refreshOnSuccess: @escaping () async -> Void,
        targetedPayRequest: Request,
        pendingRequest: Binding<Request?>,
        selectedSummary: Binding<ChatSummaryItem?>
    ) -> ChatSummaryItem {
        interactiveSummary(
            presentation: presentation,
            performFinalize: performFinalize,
            refreshOnSuccess: refreshOnSuccess,
            pay: {
                queueTargetedPay(
                    request: targetedPayRequest,
                    pendingRequest: pendingRequest,
                    selectedSummary: selectedSummary
                )
            }
        )
    }

    static func interactiveSummary<Request, ItemID>(
        presentation: MoneyChatItemPresentation,
        finalizeId: ItemID,
        performFinalize: @escaping (ItemID) async -> Bool,
        finalizeErrorMessage: @escaping () -> String?,
        refreshOnSuccess: @escaping () async -> Void,
        targetedPayRequest: Request,
        pendingRequest: Binding<Request?>,
        selectedSummary: Binding<ChatSummaryItem?>
    ) -> ChatSummaryItem {
        interactiveSummary(
            presentation: presentation,
            finalizeId: finalizeId,
            performFinalize: performFinalize,
            finalizeErrorMessage: finalizeErrorMessage,
            refreshOnSuccess: refreshOnSuccess,
            pay: {
                queueTargetedPay(
                    request: targetedPayRequest,
                    pendingRequest: pendingRequest,
                    selectedSummary: selectedSummary
                )
            }
        )
    }

    static func interactiveSummary(
        presentation: MoneyChatItemPresentation,
        performFinalize: @escaping () async -> Bool,
        refreshOnSuccess: @escaping () async -> Void,
        pay: @escaping () -> Void
    ) -> ChatSummaryItem {
        interactiveSummary(
            presentation: presentation,
            finalize: {
                await finalizeAndRefresh(
                    finalize: performFinalize,
                    refreshOnSuccess: refreshOnSuccess
                )
            },
            pay: pay
        )
    }

    static func interactiveSummary<ItemID>(
        presentation: MoneyChatItemPresentation,
        finalizeId: ItemID,
        performFinalize: @escaping (ItemID) async -> Bool,
        finalizeErrorMessage: @escaping () -> String?,
        refreshOnSuccess: @escaping () async -> Void,
        pay: @escaping () -> Void
    ) -> ChatSummaryItem {
        interactiveSummary(
            presentation: presentation,
            finalize: { [finalizeId] in
                await finalizeAndRefresh(
                    finalize: { await performFinalize(finalizeId) },
                    refreshOnSuccess: refreshOnSuccess
                )
            },
            finalizeErrorMessage: finalizeErrorMessage,
            pay: pay
        )
    }

    static func queueTargetedPay<Request>(
        request: Request,
        pendingRequest: Binding<Request?>,
        selectedSummary: Binding<ChatSummaryItem?>
    ) {
        pendingRequest.wrappedValue = request
        selectedSummary.wrappedValue = nil
    }

    static func interactiveSummary(
        presentation: MoneyChatItemPresentation,
        finalize: @escaping () async -> Bool,
        finalizeErrorMessage: @escaping () -> String? = { nil },
        pay: @escaping () -> Void
    ) -> ChatSummaryItem {
        ChatSummaryItem(
            presentation: presentation,
            onFinalize: presentation.canFinalize ? finalize : nil,
            finalizeErrorMessage: finalizeErrorMessage,
            onPay: presentation.canPay ? pay : nil
        )
    }

    static func finalizeAndRefresh(
        finalize: @escaping () async -> Bool,
        refreshOnSuccess: @escaping () async -> Void
    ) async -> Bool {
        let success = await finalize()
        if success {
            scheduleRefresh(refreshOnSuccess)
        }
        return success
    }
}
