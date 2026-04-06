import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Create Debt Section Support")
struct CreateDebtSectionSupportTests {
    @Test("lender presentation prefers resolved name and two-letter initials")
    func lenderPresentationPrefersResolvedName() throws {
        let member = try makeMember(
            userId: 11,
            fullName: "Ali Valiyev",
            role: GroupRole.member.rawValue
        )

        let presentation = CreateDebtSectionSupport.lenderPresentation(for: member)

        #expect(presentation.displayName == "Ali Valiyev")
        #expect(presentation.initials == "AV")
    }

    @Test("lender presentation falls back to user id when names are missing")
    func lenderPresentationFallsBackToUserId() throws {
        let member = try makeMember(
            userId: 42,
            fullName: nil,
            role: GroupRole.member.rawValue
        )

        let presentation = CreateDebtSectionSupport.lenderPresentation(for: member)

        #expect(presentation.displayName == String(format: "user_id_format".localized, 42))
        #expect(!presentation.initials.isEmpty)
    }

    @Test("lender name map keeps resolved display names by id")
    func lenderNamesByIdUsesResolvedDisplayNames() throws {
        let members = try [
            makeMember(userId: 2, fullName: "  Dilshod Karimov  ", role: GroupRole.owner.rawValue),
            makeMember(userId: 7, fullName: nil, role: GroupRole.member.rawValue)
        ]

        let names = CreateDebtSectionSupport.lenderNamesById(from: members)

        #expect(names[2] == "Dilshod Karimov")
        #expect(names[7] == String(format: "user_id_format".localized, 7))
    }

    private func makeMember(
        userId: Int,
        fullName: String?,
        role: Int
    ) throws -> GroupMember {
        var payload: [String: Any] = [
            "user_id": userId,
            "role": role,
            "status": MemberStatus.active.rawValue
        ]

        if let fullName {
            payload["full_name"] = fullName
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(GroupMember.self, from: data)
    }
}
