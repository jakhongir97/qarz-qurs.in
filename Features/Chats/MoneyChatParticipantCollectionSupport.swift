import Foundation

extension MoneyChatParticipantSupport {
    static func expenseParticipantTags(
        expense: Expense,
        currentUserId: Int?,
        fallbackName: (Int) -> String,
        fallbackUserIds: [Int] = [],
        excludeCreatorIfPossible: Bool
    ) -> [MoneyChatParticipantTag] {
        let tags: [MoneyChatParticipantTag]

        if let participants = expense.participants, !participants.isEmpty {
            tags = mappedTags(
                from: participants,
                currentUserId: currentUserId,
                fallbackName: fallbackName,
                userId: \.userId,
                preferredName: \.fullName
            )
        } else if let obligations = expense.obligations, !obligations.isEmpty {
            tags = participantTags(
                fromUserIds: MoneyChatPaymentSupport.participantUserIds(from: obligations),
                currentUserId: currentUserId,
                fallbackName: fallbackName
            )
        } else if !fallbackUserIds.isEmpty {
            tags = participantTags(
                fromUserIds: fallbackUserIds,
                currentUserId: currentUserId,
                fallbackName: fallbackName
            )
        } else {
            tags = []
        }

        if excludeCreatorIfPossible {
            return creatorFilteredTags(tags, creatorId: expense.creatorId)
        }
        return deduplicatedParticipantTags(tags)
    }

    static func expenseParticipantUserIds(
        expense: Expense,
        overrideUserIds: [Int] = [],
        includeCreator: Bool = true
    ) -> [Int] {
        var ids: [Int] = []

        if let participants = expense.participants, !participants.isEmpty {
            ids.append(contentsOf: participants.map(\.userId))
        }

        if ids.isEmpty, let obligations = expense.obligations, !obligations.isEmpty {
            ids.append(contentsOf: MoneyChatPaymentSupport.participantUserIds(from: obligations))
        }

        if !overrideUserIds.isEmpty {
            ids.append(contentsOf: overrideUserIds)
        }

        if includeCreator, expense.creatorId > 0 {
            ids.append(expense.creatorId)
        }

        return uniqueUserIds(ids)
    }

    static func debtParticipantTags(
        debt: Debt,
        currentUserId: Int?,
        fallbackName: (Int) -> String,
        excludeCreatorIfPossible: Bool
    ) -> [MoneyChatParticipantTag] {
        // The creditor leads the tag list. `direction` answers it first because
        // it is already viewer-relative and survives a payload that omits ids;
        // `creditorId` is the absolute fallback. `creatorId` is never consulted:
        // on an "I owe them" debt the creator is the debtor, so leading with it
        // named the wrong side of the obligation.
        var tags: [MoneyChatParticipantTag] = []
        if let creditorUserId = resolvedCreditorUserId(for: debt, currentUserId: currentUserId) {
            tags.append(
                participantTag(
                    userId: creditorUserId,
                    preferredName: nil,
                    currentUserId: currentUserId,
                    fallbackName: fallbackName
                )
            )
        }

        if let participants = debt.participants, !participants.isEmpty {
            tags.append(
                contentsOf: mappedTags(
                    from: participants,
                    currentUserId: currentUserId,
                    fallbackName: fallbackName,
                    userId: \.userId,
                    preferredName: \.fullName
                )
            )
        } else if let obligations = debt.obligations, !obligations.isEmpty {
            tags.append(
                contentsOf: participantTags(
                    fromUserIds: MoneyChatPaymentSupport.participantUserIds(from: obligations),
                    currentUserId: currentUserId,
                    fallbackName: fallbackName
                )
            )
        }

        if excludeCreatorIfPossible {
            return creatorFilteredTags(tags, creatorId: debt.creatorId)
        }
        return deduplicatedParticipantTags(tags)
    }

    /// `they_owe_me` names the viewer as the creditor outright; `i_owe_them`
    /// only says the creditor is somebody else, so the absolute id has to
    /// answer it. Nil means "unknown" and the creditor tag is simply omitted —
    /// better a short list than a confidently wrong name.
    private static func resolvedCreditorUserId(for debt: Debt, currentUserId: Int?) -> Int? {
        if debt.direction == .theyOweMe, let currentUserId { return currentUserId }
        if let creditorId = debt.creditorId, creditorId > 0 { return creditorId }
        return nil
    }

    static func bundleParticipantTags(
        bundle: ExpenseBundle,
        currentUserId: Int?,
        fallbackName: (Int) -> String
    ) -> [MoneyChatParticipantTag] {
        guard let expenses = bundle.expenses, !expenses.isEmpty else { return [] }

        let tags = expenses.flatMap { expense in
            mappedTags(
                from: expense.participants ?? [],
                currentUserId: currentUserId,
                fallbackName: fallbackName,
                userId: \.userId,
                preferredName: \.fullName
            )
        }

        return creatorFilteredTags(tags, creatorId: bundle.creatorId)
    }

    private static func mappedTags<Participant>(
        from participants: [Participant],
        currentUserId: Int?,
        fallbackName: (Int) -> String,
        userId: (Participant) -> Int,
        preferredName: (Participant) -> String?
    ) -> [MoneyChatParticipantTag] {
        participants.map { participant in
            participantTag(
                userId: userId(participant),
                preferredName: preferredName(participant),
                currentUserId: currentUserId,
                fallbackName: fallbackName
            )
        }
    }
}
