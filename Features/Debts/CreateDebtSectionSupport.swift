import Foundation

struct CreateDebtLenderPresentation: Equatable {
    let displayName: String
    let initials: String
}

enum CreateDebtSectionSupport {
    static func lenderPresentation(for member: GroupMember) -> CreateDebtLenderPresentation {
        let displayName = member.resolvedFullName
            ?? String(format: "user_id_format".localized, member.userId)

        return CreateDebtLenderPresentation(
            displayName: displayName,
            initials: initials(from: displayName)
        )
    }

    static func lenderNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, lenderPresentation(for: member).displayName)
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
