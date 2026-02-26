import Foundation

struct ChatIntentSubmitExecutionResult: Equatable {
    let success: Bool
    let errorMessage: String?
}

enum ChatIntentSubmitOutcome: Equatable {
    case success
    case failure(String)
}

enum ChatIntentSubmitCoordinator {
    static func submitGroup(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?,
        missingLenderMessage: String,
        missingParticipantsMessage: String,
        defaultFailureMessage: String,
        createDebt: (_ intent: ChatIntent, _ submission: GroupDebtSubmission) async -> ChatIntentSubmitExecutionResult,
        createExpense: (_ intent: ChatIntent, _ submission: GroupExpenseSubmission) async -> ChatIntentSubmitExecutionResult
    ) async -> ChatIntentSubmitOutcome {
        switch intent.type {
        case .debt:
            let debtResolution = ChatIntentSubmissionResolver.resolveGroupDebt(
                intent: intent,
                members: members,
                currentUserId: currentUserId
            )
            guard case .success(let debtSubmission) = debtResolution else {
                return .failure(missingLenderMessage)
            }
            let executionResult = await createDebt(intent, debtSubmission)
            return executionResult.success
                ? .success
                : .failure(executionResult.errorMessage ?? defaultFailureMessage)
        case .expense:
            let expenseResolution = ChatIntentSubmissionResolver.resolveGroupExpense(
                intent: intent,
                members: members,
                currentUserId: currentUserId
            )
            guard case .success(let expenseSubmission) = expenseResolution else {
                return .failure(missingParticipantsMessage)
            }
            let executionResult = await createExpense(intent, expenseSubmission)
            return executionResult.success
                ? .success
                : .failure(executionResult.errorMessage ?? defaultFailureMessage)
        }
    }

    static func submitPair(
        intent: ChatIntent,
        defaultFailureMessage: String,
        createDebt: (_ submission: PairDebtSubmission) async -> ChatIntentSubmitExecutionResult,
        createExpense: (_ submission: PairExpenseSubmission) async -> ChatIntentSubmitExecutionResult
    ) async -> ChatIntentSubmitOutcome {
        switch ChatIntentSubmissionResolver.resolvePair(intent: intent) {
        case .debt(let submission):
            let executionResult = await createDebt(submission)
            return executionResult.success
                ? .success
                : .failure(executionResult.errorMessage ?? defaultFailureMessage)
        case .expense(let submission):
            let executionResult = await createExpense(submission)
            return executionResult.success
                ? .success
                : .failure(executionResult.errorMessage ?? defaultFailureMessage)
        }
    }
}
