import Foundation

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
    /// The parsed creation instant, kept alongside the display `timestamp` so a
    /// shared receipt can print the exact date+time in Core `.receipt` style
    /// (the `timestamp` string is a relative "today/yesterday" label that is no
    /// use as proof). Nil when `createdAt` was missing or unparsable.
    let createdAtDate: Date?
}

enum MoneyChatPresentationSupport {}

extension MoneyChatPresentationSupport {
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
            status: expense.status.title,
            canFinalize: expense.status == .draft && isOutgoing,
            finalizeTitle: finalizeTitle,
            finalizedStatusText: ExpenseStatus.approvalPending.title,
            canPay: (expense.status == .finalized || expense.status == .partiallyAccepted) && hasPayableAmount,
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

    /// `displayAmount` is optional: a debt whose payload states no total renders
    /// an em-dash, matching the debt detail screen
    /// (`DebtDetailSections.swift:224`). It must never render "0", which reads as
    /// a real debt of nothing rather than as a figure this payload omits.
    static func debtPresentation(
        debt: Debt,
        currentUserId: Int?,
        displayAmount: Int?,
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
            status: debt.status.title,
            canFinalize: debt.status == .draft && isOutgoing,
            finalizeTitle: finalizeTitle,
            finalizedStatusText: DebtStatus.approvalPending.title,
            canPay: (debt.status == .active || debt.status == .partiallyAccepted) && hasPayableAmount,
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
            status: bundle.status.title,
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
            cardStatus: MoneyChatCardStatus(bundleStatus: bundle.status),
            createdAtDate: MoneyChatFormatSupport.parseDate(bundle.createdAt)
        )
    }

    private static func itemPresentation(
        id: String,
        type: String,
        title: String,
        amountMinorUnits: Int?,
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
            // The em-dash is the placeholder for a figure the payload does not
            // carry — same convention as the debt detail screen and the balance
            // hero. Formatting a substituted 0 here would state an amount the
            // server never sent.
            amount: amountMinorUnits.map {
                MoneyCodec.currencyString(fromMinorUnits: $0, code: currencyCode ?? "UZS")
            } ?? "—",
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
            cardStatus: cardStatus,
            createdAtDate: MoneyChatFormatSupport.parseDate(createdAt)
        )
    }
}
