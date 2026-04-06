import Foundation

enum MoneyChatParticipantSupport {}

extension MoneyChatParticipantSupport {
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
}
