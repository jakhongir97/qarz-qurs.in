import Foundation

extension MoneyChatPaymentSupport {
    static func targetedPayDefaults(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayDefaults {
        MoneyChatTargetedPayDefaults(
            target: PayTarget(sourceType: sourceType, sourceId: sourceId),
            defaultAmount: defaultAmount,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    static func targetedPayRequest(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayRequest {
        let defaults = targetedPayDefaults(
            sourceType: sourceType,
            sourceId: sourceId,
            defaultAmount: defaultAmount,
            currencyCode: currencyCode
        )
        return MoneyChatTargetedPayRequest(
            target: defaults.target,
            defaultAmount: defaults.defaultAmount,
            defaultPayCurrencyCode: defaults.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaults.defaultSourceCurrencyCode
        )
    }

    static func targetedPayRequest(for expense: Expense, defaultAmount: Int?) -> MoneyChatTargetedPayRequest {
        targetedPayRequest(
            sourceType: .expense,
            sourceId: expense.id,
            defaultAmount: defaultAmount,
            currencyCode: expenseCurrencyCode(expense)
        )
    }

    static func targetedPayRequest(for debt: Debt, defaultAmount: Int?) -> MoneyChatTargetedPayRequest {
        targetedPayRequest(
            sourceType: .debt,
            sourceId: debt.id,
            defaultAmount: defaultAmount,
            currencyCode: debtCurrencyCode(debt)
        )
    }

    static func targetRemainingAmount(
        options: [PayTargetOption],
        sourceType: ObligationSourceType,
        sourceId: Int
    ) -> Int? {
        guard let option = options.first(where: { option in
            option.sourceType == sourceType && option.sourceId == sourceId
        }) else {
            return nil
        }
        let remaining = max(option.remainingAmount, 0)
        return remaining > 0 ? remaining : nil
    }

    static func payableAmountForExpense(
        expense: Expense,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        displayAmount: Int,
        shareAmount: Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .expense, sourceId: expense.id) {
            return remaining
        }
        guard let currentUserId,
              let net = expenseNetAmount(
                expense: expense,
                userId: currentUserId,
                displayAmount: displayAmount,
                shareAmount: shareAmount
              ),
              net < 0 else { return nil }
        return -net
    }

    static func payableAmountForDebt(
        debt: Debt,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        totalAmount: Int,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .debt, sourceId: debt.id) {
            return remaining
        }
        guard let currentUserId,
              let net = debtNetAmount(
                debt: debt,
                userId: currentUserId,
                totalAmount: totalAmount,
                allowNonParticipantFallback: allowNonParticipantFallback
              ) else { return nil }
        if net < 0 { return -net }
        if debt.mode == .repayExact, debt.borrowerId == currentUserId {
            return totalAmount > 0 ? totalAmount : nil
        }
        return nil
    }
}
