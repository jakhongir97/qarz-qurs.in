import Foundation

enum MoneyChatParticipantSupport {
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

    static func preferredName(for userId: Int, pair: Pair?) -> String? {
        if let other = pair?.other, other.id == userId {
            return MoneyChatFormatSupport.cleanedName(other.fullName)
        }

        return pair?.users?
            .first(where: { $0.id == userId })?
            .fullName
            .flatMap(MoneyChatFormatSupport.cleanedName)
    }

    static func preferredName(for userId: Int, members: [GroupMember]) -> String? {
        members.first(where: { $0.userId == userId })?.resolvedFullName
    }

    static func pairDisplayName(
        for userId: Int,
        currentUserId: Int?,
        pair: Pair?,
        fallbackCounterpartyName: String?,
        currentUserLabel: String,
        fallbackFormat: String
    ) -> String {
        resolvedDisplayName(
            isCurrentUser: currentUserId == userId,
            preferredName: preferredName(for: userId, pair: pair),
            currentUserLabel: currentUserLabel
        ) {
            if let currentUserId,
               userId != currentUserId,
               let fallbackCounterpartyName = MoneyChatFormatSupport.cleanedName(fallbackCounterpartyName) {
                return fallbackCounterpartyName
            }

            return String(format: fallbackFormat, userId)
        }
    }

    static func memberDisplayName(
        for userId: Int,
        currentUserId: Int?,
        members: [GroupMember],
        currentUserLabel: String,
        fallbackFormat: String,
        transformPreferredName: (String) -> String = { $0 }
    ) -> String {
        resolvedDisplayName(
            isCurrentUser: currentUserId == userId,
            preferredName: preferredName(for: userId, members: members),
            currentUserLabel: currentUserLabel,
            transformPreferredName: transformPreferredName
        ) {
            String(format: fallbackFormat, userId)
        }
    }

    static func resolvedDisplayName(
        isCurrentUser: Bool,
        preferredName: String?,
        currentUserLabel: String,
        transformPreferredName: (String) -> String = { $0 },
        fallbackName: () -> String
    ) -> String {
        if isCurrentUser {
            return currentUserLabel
        }

        if let preferredName = MoneyChatFormatSupport.cleanedName(preferredName) {
            return transformPreferredName(preferredName)
        }

        return fallbackName()
    }

    static func avatarText(
        isCurrentUser: Bool,
        preferredName: String?,
        currentUserName: String?,
        currentUserFallback: String,
        fallbackAvatar: String = "?"
    ) -> String {
        if isCurrentUser {
            let currentLabel = MoneyChatFormatSupport.cleanedName(currentUserName) ?? currentUserFallback
            return MoneyChatFormatSupport.initials(from: currentLabel)
        }

        if let preferredName = MoneyChatFormatSupport.cleanedName(preferredName) {
            return MoneyChatFormatSupport.initials(from: preferredName)
        }

        return fallbackAvatar
    }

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

    static func participantTag(
        userId: Int,
        preferredName: String?,
        currentUserId: Int?,
        fallbackName: (Int) -> String
    ) -> MoneyChatParticipantTag {
        let resolvedName = MoneyChatFormatSupport.cleanedName(preferredName) ?? fallbackName(userId)
        return MoneyChatParticipantTag(
            id: userId,
            name: resolvedName,
            isCurrentUser: currentUserId == userId
        )
    }

    static func participantTags(
        fromUserIds ids: [Int],
        currentUserId: Int?,
        fallbackName: (Int) -> String
    ) -> [MoneyChatParticipantTag] {
        deduplicatedParticipantTags(
            ids.map {
                participantTag(
                    userId: $0,
                    preferredName: nil,
                    currentUserId: currentUserId,
                    fallbackName: fallbackName
                )
            }
        )
    }

    static func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        MoneyChatFormatSupport.deduplicatedParticipantTags(tags)
    }

    static func creatorFilteredTags(_ tags: [MoneyChatParticipantTag], creatorId: Int) -> [MoneyChatParticipantTag] {
        let unique = deduplicatedParticipantTags(tags)
        let withoutCreator = unique.filter { $0.id != creatorId }
        return withoutCreator.isEmpty ? unique : withoutCreator
    }

    static func uniqueUserIds(_ ids: [Int]) -> [Int] {
        var seen = Set<Int>()
        return ids.filter { seen.insert($0).inserted }
    }
}
