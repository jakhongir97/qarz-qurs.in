import Foundation

struct CreateExpenseParticipantPresentation: Equatable {
    let displayName: String
    let initials: String
}

enum CreateExpenseSectionSupport {
    static func memberPresentation(for member: GroupMember) -> CreateExpenseParticipantPresentation {
        let displayName = member.resolvedFullName
            ?? String(format: "user_format".localized, "\(member.userId)")

        return CreateExpenseParticipantPresentation(
            displayName: displayName,
            initials: initials(from: displayName)
        )
    }

    static func memberNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, memberPresentation(for: member).displayName)
            }
        )
    }

    static func initials(from displayName: String) -> String {
        let words = displayName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}
