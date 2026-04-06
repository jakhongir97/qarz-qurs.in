import Foundation

extension MoneyChatParticipantSupport {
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
