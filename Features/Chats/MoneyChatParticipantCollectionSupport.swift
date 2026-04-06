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
        var tags: [MoneyChatParticipantTag] = [
            participantTag(
                userId: debt.borrowerId,
                preferredName: nil,
                currentUserId: currentUserId,
                fallbackName: fallbackName
            )
        ]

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
