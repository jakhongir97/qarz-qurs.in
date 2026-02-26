import Foundation

struct GroupDebtSubmission: Equatable {
    let borrowerId: Int
    let lenderIds: [Int]
    let customAmountsByLenderId: [Int: String]
}

enum GroupDebtSubmissionError: Error, Equatable {
    case missingBorrower
    case missingLenders
}

struct GroupExpenseSubmission: Equatable {
    let participants: [Int]
    let customSharesByUserId: [Int: String]
}

enum GroupExpenseSubmissionError: Error, Equatable {
    case missingParticipants
}

struct PairDebtSubmission: Equatable {
    let title: String
    let amount: String
    let mode: DebtMode
    let note: String
    let currencyCode: String
}

struct PairExpenseSubmission: Equatable {
    let title: String
    let amount: String
    let splitType: SplitType
    let participants: [Int]
    let currencyCode: String
}

enum PairChatSubmission: Equatable {
    case debt(PairDebtSubmission)
    case expense(PairExpenseSubmission)
}

struct ChatIntentSubmissionResolver {
    static func resolveGroupDebt(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Result<GroupDebtSubmission, GroupDebtSubmissionError> {
        let validMemberIds = Set(members.map(\.userId))
        guard !validMemberIds.isEmpty else {
            return .failure(.missingLenders)
        }

        let borrowerId: Int?
        if intent.isBorrowerCurrentUser {
            borrowerId = currentUserId
        } else {
            borrowerId = intent.counterpartyId
        }

        guard let resolvedBorrowerId = borrowerId else {
            return .failure(.missingBorrower)
        }

        var selectedLenders = intent.participantIds.intersection(validMemberIds)
        selectedLenders.remove(resolvedBorrowerId)

        if selectedLenders.isEmpty {
            if intent.isBorrowerCurrentUser,
               let counterpartyId = intent.counterpartyId,
               counterpartyId != resolvedBorrowerId,
               validMemberIds.contains(counterpartyId) {
                selectedLenders = [counterpartyId]
            } else if let currentUserId,
                      currentUserId != resolvedBorrowerId,
                      validMemberIds.contains(currentUserId) {
                selectedLenders = [currentUserId]
            }
        }

        let lenderIds = Array(selectedLenders).sorted()
        guard !lenderIds.isEmpty else {
            return .failure(.missingLenders)
        }

        let customAmountsByLenderId: [Int: String]
        if intent.debtSplitType == .custom {
            customAmountsByLenderId = Dictionary(uniqueKeysWithValues: lenderIds.compactMap { lenderId in
                guard let amount = intent.debtCustomAmounts[lenderId], amount > 0 else { return nil }
                return (lenderId, String(amount))
            })
        } else {
            customAmountsByLenderId = [:]
        }

        return .success(
            GroupDebtSubmission(
                borrowerId: resolvedBorrowerId,
                lenderIds: lenderIds,
                customAmountsByLenderId: customAmountsByLenderId
            )
        )
    }

    static func resolveGroupExpense(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Result<GroupExpenseSubmission, GroupExpenseSubmissionError> {
        let validMemberIds = Set(members.map(\.userId))
        var participants = intent.participantIds.intersection(validMemberIds)

        if let currentUserId {
            participants.insert(currentUserId)
        }

        let resolvedParticipants = Array(participants).sorted()

        if let currentUserId {
            let hasOtherParticipant = resolvedParticipants.contains { $0 != currentUserId }
            guard hasOtherParticipant else {
                return .failure(.missingParticipants)
            }
        } else {
            guard !resolvedParticipants.isEmpty else {
                return .failure(.missingParticipants)
            }
        }

        let customSharesByUserId: [Int: String]
        if intent.debtSplitType == .custom {
            customSharesByUserId = Dictionary(uniqueKeysWithValues: resolvedParticipants.compactMap { participantId in
                guard let amount = intent.debtCustomAmounts[participantId], amount > 0 else { return nil }
                return (participantId, String(amount))
            })
        } else {
            customSharesByUserId = [:]
        }

        return .success(
            GroupExpenseSubmission(
                participants: resolvedParticipants,
                customSharesByUserId: customSharesByUserId
            )
        )
    }

    static func resolvePair(intent: ChatIntent) -> PairChatSubmission {
        let amountText = String(intent.amount)
        switch intent.type {
        case .debt:
            return .debt(
                PairDebtSubmission(
                    title: intent.title,
                    amount: amountText,
                    mode: intent.debtMode,
                    note: intent.rawText,
                    currencyCode: intent.currency
                )
            )
        case .expense:
            return .expense(
                PairExpenseSubmission(
                    title: intent.title,
                    amount: amountText,
                    splitType: .equal,
                    participants: [],
                    currencyCode: intent.currency
                )
            )
        }
    }
}
