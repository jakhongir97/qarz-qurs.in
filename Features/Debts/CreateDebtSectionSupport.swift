import Foundation

struct CreateDebtLenderPresentation: Equatable {
    let displayName: String
}

enum CreateDebtSectionSupport {
    static func lenderPresentation(for member: GroupMember) -> CreateDebtLenderPresentation {
        let displayName = member.resolvedFullName
            ?? "member".localized

        return CreateDebtLenderPresentation(displayName: displayName)
    }

    static func lenderNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, lenderPresentation(for: member).displayName)
            }
        )
    }

    /// Short, name-based summary of who must accept the debt. Returns the
    /// joined names for one or two lenders; nil for none or 3+ so callers can
    /// fall back to a generic plural phrase instead of clumsy count grammar.
    static func acceptanceNamesSummary(
        selectedMemberIds: Set<Int>,
        lenderNamesById: [Int: String]
    ) -> String? {
        let names = selectedMemberIds.sorted().compactMap { lenderNamesById[$0] }
        guard !names.isEmpty, names.count <= 2 else { return nil }
        return names.joined(separator: ", ")
    }
}
