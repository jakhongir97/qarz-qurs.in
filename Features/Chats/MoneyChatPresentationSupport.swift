import SwiftUI
import UIKit

struct MoneyChatItemPresentation {
    let id: String
    let type: String
    let title: String
    let amount: String
    let status: String?
    let canFinalize: Bool
    let finalizeTitle: String?
    let finalizedStatusText: String?
    let canPay: Bool
    let payTitle: String?
    let detail: MoneyChatDetail?
    let meta: String?
    let sender: String?
    let senderLabel: String?
    let avatarText: String?
    let participantTags: [MoneyChatParticipantTag]
    let timestamp: String?
    let isOutgoing: Bool
    let badge: String?
    let cardType: MoneyChatCardType?
    let cardStatus: MoneyChatCardStatus?
}

enum MoneyChatPresentationSupport {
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
        refreshOnSuccess: @escaping () async -> Void,
        targetedPayRequest: Request,
        pendingRequest: Binding<Request?>,
        selectedSummary: Binding<ChatSummaryItem?>
    ) -> ChatSummaryItem {
        interactiveSummary(
            presentation: presentation,
            finalizeId: finalizeId,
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
        pay: @escaping () -> Void
    ) -> ChatSummaryItem {
        ChatSummaryItem(
            presentation: presentation,
            onFinalize: presentation.canFinalize ? finalize : nil,
            onPay: presentation.canPay ? pay : nil
        )
    }

    static func finalizeAndRefresh(
        finalize: @escaping () async -> Bool,
        refreshOnSuccess: @escaping () async -> Void
    ) async -> Bool {
        let success = await finalize()
        if success {
            await refreshOnSuccess()
        }
        return success
    }

    static func expensePresentation(
        expense: Expense,
        currentUserId: Int?,
        displayAmount: Int,
        currencyCode: String?,
        detail: MoneyChatDetail?,
        meta: String?,
        sender: String?,
        senderLabel: String?,
        avatarText: String?,
        participantTags: [MoneyChatParticipantTag] = [],
        hasPayableAmount: Bool,
        typeTitle: String,
        badgeTitle: String,
        finalizeTitle: String,
        payTitle: String,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String
    ) -> MoneyChatItemPresentation {
        let isOutgoing = expense.creatorId == currentUserId
        return itemPresentation(
            id: "expense-\(expense.id)",
            type: typeTitle,
            title: expense.title,
            amountMinorUnits: displayAmount,
            currencyCode: currencyCode,
            status: expense.status.title.uppercased(),
            canFinalize: expense.status == .draft && isOutgoing,
            finalizeTitle: finalizeTitle,
            finalizedStatusText: ExpenseStatus.finalized.title.uppercased(),
            canPay: expense.status == .finalized && hasPayableAmount,
            payTitle: payTitle,
            detail: detail,
            meta: meta,
            sender: sender,
            senderLabel: senderLabel,
            avatarText: avatarText,
            participantTags: participantTags,
            createdAt: expense.createdAt,
            todayLocalizationKey: todayLocalizationKey,
            yesterdayLocalizationKey: yesterdayLocalizationKey,
            isOutgoing: isOutgoing,
            badge: badgeTitle,
            cardType: .expense,
            cardStatus: MoneyChatCardStatus(expenseStatus: expense.status)
        )
    }

    static func debtPresentation(
        debt: Debt,
        currentUserId: Int?,
        displayAmount: Int,
        currencyCode: String?,
        detail: MoneyChatDetail?,
        meta: String?,
        sender: String?,
        senderLabel: String?,
        avatarText: String?,
        participantTags: [MoneyChatParticipantTag] = [],
        hasPayableAmount: Bool,
        typeTitle: String,
        badgeTitle: String,
        finalizeTitle: String,
        payTitle: String,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String
    ) -> MoneyChatItemPresentation {
        let isOutgoing = debt.creatorId == currentUserId
        return itemPresentation(
            id: "debt-\(debt.id)",
            type: typeTitle,
            title: debt.title,
            amountMinorUnits: displayAmount,
            currencyCode: currencyCode,
            status: debt.status.title.uppercased(),
            canFinalize: debt.status == .draft && isOutgoing,
            finalizeTitle: finalizeTitle,
            finalizedStatusText: DebtStatus.active.title.uppercased(),
            canPay: debt.status == .active && hasPayableAmount,
            payTitle: payTitle,
            detail: detail,
            meta: meta,
            sender: sender,
            senderLabel: senderLabel,
            avatarText: avatarText,
            participantTags: participantTags,
            createdAt: debt.createdAt,
            todayLocalizationKey: todayLocalizationKey,
            yesterdayLocalizationKey: yesterdayLocalizationKey,
            isOutgoing: isOutgoing,
            badge: badgeTitle,
            cardType: .debt,
            cardStatus: MoneyChatCardStatus(debtStatus: debt.status)
        )
    }

    static func bundlePresentation(
        bundle: ExpenseBundle,
        currentUserId: Int?,
        amount: String,
        meta: String?,
        sender: String?,
        senderLabel: String?,
        avatarText: String?,
        participantTags: [MoneyChatParticipantTag] = [],
        typeTitle: String,
        badgeTitle: String,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String
    ) -> MoneyChatItemPresentation {
        let isOutgoing = bundle.creatorId == currentUserId
        return MoneyChatItemPresentation(
            id: "bundle-\(bundle.id)",
            type: typeTitle,
            title: bundle.title,
            amount: amount,
            status: bundle.status.title.uppercased(),
            canFinalize: false,
            finalizeTitle: nil,
            finalizedStatusText: nil,
            canPay: false,
            payTitle: nil,
            detail: nil,
            meta: meta,
            sender: sender,
            senderLabel: senderLabel,
            avatarText: avatarText,
            participantTags: participantTags,
            timestamp: MoneyChatFormatSupport.timeLabel(
                bundle.createdAt,
                todayLocalizationKey: todayLocalizationKey,
                yesterdayLocalizationKey: yesterdayLocalizationKey
            ),
            isOutgoing: isOutgoing,
            badge: badgeTitle,
            cardType: .bundle,
            cardStatus: MoneyChatCardStatus(bundleStatus: bundle.status)
        )
    }

    static func refreshContentAndPayTargets(
        fetchContent: () async -> Void,
        fetchTargetOptions: () async -> Void
    ) async {
        async let content: Void = fetchContent()
        async let targets: Void = fetchTargetOptions()
        _ = await (content, targets)
    }

    static func scheduleRefresh(
        _ refresh: @escaping () async -> Void
    ) {
        Task {
            await refresh()
        }
    }

    static func presentPendingTargetedPayIfNeeded<Request>(
        pendingRequest: inout Request?,
        activeRequest: inout Request?,
        blockers: [Bool]
    ) {
        guard let pending = pendingRequest else { return }
        guard activeRequest == nil else { return }
        guard !blockers.contains(true) else { return }

        pendingRequest = nil
        activeRequest = pending
    }

    static func keyboardAnimationDuration(from notification: Notification) -> Double {
        let value = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber
        return value?.doubleValue ?? 0.25
    }

    static func isKeyboardVisibleFromFrame(_ notification: Notification) -> Bool {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return false
        }
        return keyboardFrame.minY < UIScreen.main.bounds.height
    }

    static func keyboardAnimation(from notification: Notification) -> Animation {
        let duration = keyboardAnimationDuration(from: notification)
        guard let rawValue = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue,
              let curve = UIView.AnimationCurve(rawValue: rawValue) else {
            return .easeOut(duration: duration)
        }

        switch curve {
        case .easeInOut:
            return .easeInOut(duration: duration)
        case .easeIn:
            return .easeIn(duration: duration)
        case .easeOut:
            return .easeOut(duration: duration)
        case .linear:
            return .linear(duration: duration)
        @unknown default:
            return .easeOut(duration: duration)
        }
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animated: Bool
    ) {
        scrollToBottom(
            anchorId: anchorId,
            using: scrollProxy,
            animation: animated ? .easeOut(duration: 0.2) : nil
        )
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animation: Animation?
    ) {
        let performScroll = {
            scrollProxy.scrollTo(anchorId, anchor: .bottom)
        }

        if let animation {
            withAnimation(animation) {
                performScroll()
            }
        } else {
            performScroll()
        }
    }

    private static func itemPresentation(
        id: String,
        type: String,
        title: String,
        amountMinorUnits: Int,
        currencyCode: String?,
        status: String?,
        canFinalize: Bool,
        finalizeTitle: String?,
        finalizedStatusText: String?,
        canPay: Bool,
        payTitle: String?,
        detail: MoneyChatDetail?,
        meta: String?,
        sender: String?,
        senderLabel: String?,
        avatarText: String?,
        participantTags: [MoneyChatParticipantTag],
        createdAt: String?,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String,
        isOutgoing: Bool,
        badge: String?,
        cardType: MoneyChatCardType?,
        cardStatus: MoneyChatCardStatus?
    ) -> MoneyChatItemPresentation {
        MoneyChatItemPresentation(
            id: id,
            type: type,
            title: title,
            amount: MoneyCodec.currencyString(fromMinorUnits: amountMinorUnits, code: currencyCode ?? "UZS"),
            status: status,
            canFinalize: canFinalize,
            finalizeTitle: finalizeTitle,
            finalizedStatusText: finalizedStatusText,
            canPay: canPay,
            payTitle: payTitle,
            detail: detail,
            meta: meta,
            sender: sender,
            senderLabel: senderLabel,
            avatarText: avatarText,
            participantTags: participantTags,
            timestamp: MoneyChatFormatSupport.timeLabel(
                createdAt,
                todayLocalizationKey: todayLocalizationKey,
                yesterdayLocalizationKey: yesterdayLocalizationKey
            ),
            isOutgoing: isOutgoing,
            badge: badge,
            cardType: cardType,
            cardStatus: cardStatus
        )
    }
}
