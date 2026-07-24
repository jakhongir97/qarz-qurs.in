import Foundation

struct CreateExpenseParticipantPresentation: Equatable {
    let displayName: String
}

enum CreateExpenseSectionSupport {
    static func memberPresentation(for member: GroupMember) -> CreateExpenseParticipantPresentation {
        let displayName = member.resolvedFullName
            ?? String(format: "user_format".localized, "\(member.userId)")

        return CreateExpenseParticipantPresentation(displayName: displayName)
    }

    static func memberNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, memberPresentation(for: member).displayName)
            }
        )
    }
}
