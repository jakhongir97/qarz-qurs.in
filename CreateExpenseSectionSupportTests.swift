import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Create Expense Section Support")
struct CreateExpenseSectionSupportTests {
    @Test("member presentation prefers resolved name and initials")
    func memberPresentationPrefersResolvedName() throws {
        let member = try makeMember(
            userId: 14,
            fullName: "Aziza Toshpulatova",
            role: GroupRole.member.rawValue
        )

        let presentation = CreateExpenseSectionSupport.memberPresentation(for: member)

        #expect(presentation.displayName == "Aziza Toshpulatova")
        #expect(presentation.initials == "AT")
    }

    @Test("member presentation falls back to localized user label")
    func memberPresentationFallsBackToUserLabel() throws {
        let member = try makeMember(
            userId: 21,
            fullName: nil,
            role: GroupRole.member.rawValue
        )

        let presentation = CreateExpenseSectionSupport.memberPresentation(for: member)

        #expect(presentation.displayName == String(format: "user_format".localized, "21"))
        #expect(!presentation.initials.isEmpty)
    }

    @Test("member name map keeps resolved names by user id")
    func memberNamesByIdUsesResolvedNames() throws {
        let members = try [
            makeMember(userId: 3, fullName: "  Malik Rakhimov ", role: GroupRole.owner.rawValue),
            makeMember(userId: 8, fullName: nil, role: GroupRole.member.rawValue)
        ]

        let names = CreateExpenseSectionSupport.memberNamesById(from: members)

        #expect(names[3] == "Malik Rakhimov")
        #expect(names[8] == String(format: "user_format".localized, "8"))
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
