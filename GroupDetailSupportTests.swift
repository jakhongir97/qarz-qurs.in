import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Group Detail Support")
struct GroupDetailSupportTests {
    @Test("group profile snapshot derives fallback copy and aggregate counts")
    func testGroupProfileSnapshot() throws {
        let group = try decodedGroup(
            [
                "id": 42,
                "title": "Weekend Trip",
                "description": "   ",
                "status": GroupStatus.archived.rawValue,
                "owner_id": 7,
                "current_user_takes_sum": 4500,
                "current_user_owes_sum": 1200,
                "created_at": "invalid-date"
            ]
        )
        let members = try [
            decodedMember(["user_id": 7, "full_name": "Ali Valiyev", "role": GroupRole.owner.rawValue, "status": MemberStatus.active.rawValue]),
            decodedMember(["user_id": 8, "first_name": "Nodira", "last_name": "Saidova", "role": GroupRole.member.rawValue, "status": MemberStatus.invited.rawValue])
        ]
        let expenses = try [
            decodedExpense(["id": 1, "scope_id": 42, "title": "Taxi", "total_paid": 1200, "status": ExpenseStatus.finalized.rawValue]),
            decodedExpense(["id": 2, "scope_id": 42, "title": "Dinner", "total_paid": 800, "status": ExpenseStatus.settled.rawValue])
        ]
        let debts = try [
            decodedDebt(["id": 11, "scope_id": 42, "borrower_id": 8, "title": "Loan A", "status": DebtStatus.draft.rawValue]),
            decodedDebt(["id": 12, "scope_id": 42, "borrower_id": 8, "title": "Loan B", "status": DebtStatus.active.rawValue]),
            decodedDebt(["id": 13, "scope_id": 42, "borrower_id": 8, "title": "Loan C", "status": DebtStatus.settled.rawValue])
        ]
        let bundles = [
            ExpenseBundle(id: 1, groupId: 42, creatorId: 7, title: "Food", note: nil, status: .draft, finalizedAt: nil, settledAt: nil, createdAt: "2026-01-01T00:00:00Z", expenses: nil, summary: nil),
            ExpenseBundle(id: 2, groupId: 42, creatorId: 7, title: "Transport", note: nil, status: .finalized, finalizedAt: nil, settledAt: nil, createdAt: "2026-01-02T00:00:00Z", expenses: nil, summary: nil)
        ]

        let snapshot = GroupProfileSnapshot.make(
            group: group,
            members: members,
            expenses: expenses,
            debts: debts,
            bundles: bundles
        )

        #expect(snapshot.title == "Weekend Trip")
        #expect(snapshot.description == "no_description".localized)
        #expect(snapshot.initials == "WT")
        #expect(snapshot.statusText == "status_archived".localized)
        #expect(snapshot.isArchived == true)
        #expect(snapshot.createdAtText == "unknown".localized)
        #expect(snapshot.memberCount == 2)
        #expect(snapshot.expenseCount == 2)
        #expect(snapshot.openDebtsCount == 2)
        #expect(snapshot.bundleCount == 2)
        #expect(snapshot.totalSpendMinorUnits == 2000)
        #expect(snapshot.netAmountMinorUnits == 3300)
    }

    @Test("group member presentation resolves names and fallback initials")
    func testGroupMemberPresentation() throws {
        let namedMember = try decodedMember(
            [
                "user_id": 9,
                "first_name": "Dilshod",
                "last_name": "Karimov",
                "role": GroupRole.admin.rawValue,
                "status": MemberStatus.left.rawValue
            ]
        )
        let namedPresentation = GroupMemberPresentation(member: namedMember)
        #expect(namedPresentation.displayName == "Dilshod Karimov")
        #expect(namedPresentation.initials == "DK")
        #expect(namedPresentation.roleText == GroupRole.admin.title.uppercased())
        #expect(namedPresentation.statusText == "status_left".localized)

        let fallbackMember = try decodedMember(
            [
                "user_id": 15,
                "role": GroupRole.member.rawValue,
                "status": MemberStatus.removed.rawValue
            ]
        )
        let fallbackPresentation = GroupMemberPresentation(member: fallbackMember)
        #expect(fallbackPresentation.displayName == String(format: "label_user_id".localized, 15))
        let fallbackWords = fallbackPresentation.displayName.split(whereSeparator: \.isWhitespace)
        let expectedFallbackInitials = "\(fallbackWords.first?.first ?? Character("?"))\(fallbackWords.last?.first ?? Character("?"))".uppercased()
        #expect(fallbackPresentation.initials == expectedFallbackInitials)
        #expect(fallbackPresentation.userIdText == String(format: "label_user_id".localized, 15))
        #expect(fallbackPresentation.statusText == "status_removed".localized)
    }

    private func decodedGroup(_ payload: [String: Any]) throws -> AppGroup {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(AppGroup.self, from: data)
    }

    private func decodedMember(_ payload: [String: Any]) throws -> GroupMember {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(GroupMember.self, from: data)
    }

    private func decodedExpense(_ payload: [String: Any]) throws -> Expense {
        let merged = [
            "creator_id": 7,
            "split_type": SplitType.equal.rawValue,
            "planned_amount": 0
        ].merging(payload, uniquingKeysWith: { _, new in new })
        let data = try JSONSerialization.data(withJSONObject: merged)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    private func decodedDebt(_ payload: [String: Any]) throws -> Debt {
        let merged = [
            "creator_id": 7,
            "mode": DebtMode.collectOnly.rawValue
        ].merging(payload, uniquingKeysWith: { _, new in new })
        let data = try JSONSerialization.data(withJSONObject: merged)
        return try JSONDecoder().decode(Debt.self, from: data)
    }
}
