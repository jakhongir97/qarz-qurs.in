import Foundation

enum MoneyChatPaymentSupport {
    static func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        return MoneyCodec.minorUnits(fromMajorString: amount)
    }

    /// A chat bubble states what the expense IS, not how much of it has been
    /// settled. `total_paid` is now summed from the obligation payment ledger, so
    /// preferring it turned a 500 000 dinner with 100 000 reimbursed into a
    /// 100 000 expense — and halved every "You owe" line derived from it.
    /// `planned_amount` is the expense; `total_paid` survives only as a floor for
    /// a row that somehow carries no planned amount at all.
    static func expenseDisplayAmount(_ expense: Expense) -> Int {
        if expense.plannedAmount > 0 { return expense.plannedAmount }
        if expense.totalPaid > 0 { return expense.totalPaid }
        return 0
    }

    /// The debt's headline figure, or `nil` when nothing on the wire carries one.
    ///
    /// Optional on purpose. The chain used to end in `return 0`, reached through
    /// `target_amount` and `per_member_amount` — neither of which any debt
    /// endpoint sends (`ShowDebtAction.php:90-120`,
    /// `ListGroupDebtsAction.php:45-66`, `ListPairDebtsAction.php:40-75`), so a
    /// draft debt of 500 000 so'm rendered in the thread as "0 so'm". A debt of
    /// nothing is a different claim from a debt whose amount this payload does
    /// not state, and only the second one is ever true here.
    ///
    /// `finalized_amount` is authoritative once finalize has run
    /// (`CreateDebtCoreAction.php:66` leaves it null before that). Until then the
    /// participants' `planned_amount` sum is the debt — the same reading
    /// `DebtDetailSnapshot.plannedTotalMinor` gives the detail screen, reused so
    /// the two surfaces cannot drift. Both list endpoints omit `participants`
    /// entirely, which is why a list-sourced draft still resolves to nil and the
    /// caller-supplied `fallbackAmount` (the amount this device just typed into
    /// the create sheet) is the last resort.
    static func debtDisplayAmount(_ debt: Debt, fallbackAmount: Int?) -> Int? {
        if let value = parseAmount(debt.finalizedAmount) { return value }
        if let planned = DebtDetailSnapshot.plannedTotalMinor(for: debt) { return planned }
        return fallbackAmount
    }

    static func netAmount(from obligations: [ObligationSnapshot], userId: Int) -> Int? {
        var net = 0
        var involved = false
        for obligation in obligations {
            let amount = obligation.remainingAmount ?? obligation.amount
            if obligation.creditorId == userId || obligation.toUserId == userId {
                net += amount
                involved = true
            }
            if obligation.debtorId == userId || obligation.fromUserId == userId {
                net -= amount
                involved = true
            }
        }
        return involved ? net : nil
    }

    static func participantUserIds(from obligations: [ObligationSnapshot]?) -> [Int] {
        guard let obligations, !obligations.isEmpty else { return [] }
        return obligations.flatMap { obligation -> [Int] in
            var ids: [Int] = []
            if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                ids.append(debtorId)
            }
            if let creditorId = obligation.creditorId ?? obligation.toUserId {
                ids.append(creditorId)
            }
            return ids
        }
    }

    static func currencyCode(from obligations: [ObligationSnapshot]?) -> String? {
        guard let obligations else { return nil }
        let codes = Set(obligations.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        return codes.count == 1 ? codes.first : nil
    }

    static func expenseCurrencyCode(_ expense: Expense) -> String? {
        expense.currencyCode ?? currencyCode(from: expense.obligations)
    }

    static func debtCurrencyCode(_ debt: Debt) -> String? {
        debt.currencyCode ?? currencyCode(from: debt.obligations)
    }

    static func expenseDetail(
        expense: Expense,
        currentUserId: Int?,
        displayAmount: Int,
        shareAmount: Int?,
        copyStyle: MoneyChatSurfaceCopy
    ) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        return MoneyChatDetailSupport.contextualDetailLine(
            isDraft: expense.status == .draft,
            netAmount: expenseNetAmount(
                expense: expense,
                userId: currentUserId,
                displayAmount: displayAmount,
                shareAmount: shareAmount
            ),
            currencyCode: expenseCurrencyCode(expense),
            copyStyle: copyStyle
        )
    }

    /// `totalAmount` is optional because `debtDisplayAmount` is: a debt whose
    /// planned total this payload does not state cannot have a "you owe" line
    /// derived from it, and inventing one from `0` is how the fabricated zero
    /// used to reach the reader.
    static func debtDetail(
        debt: Debt,
        currentUserId: Int?,
        totalAmount: Int?,
        allowNonParticipantFallback: Bool,
        copyStyle: MoneyChatSurfaceCopy
    ) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        return MoneyChatDetailSupport.contextualDetailLine(
            isDraft: debt.status == .draft,
            netAmount: debtNetAmount(
                debt: debt,
                userId: currentUserId,
                totalAmount: totalAmount,
                allowNonParticipantFallback: allowNonParticipantFallback
            ),
            currencyCode: debtCurrencyCode(debt),
            copyStyle: copyStyle
        )
    }

    /// `splitType` is optional because the wire value is (handoff §19.1): a
    /// split type this build does not know costs the meta caption — it must
    /// not read as "equal split", a claim about how the money divides.
    static func expenseMeta(
        splitType: SplitType?,
        participantCount: Int,
        copyStyle: MoneyChatSurfaceCopy
    ) -> String? {
        guard let splitType else { return nil }
        return String(
            format: copyStyle.expenseMetaFormatKey.localized,
            splitType.title,
            max(participantCount, 2)
        )
    }

    /// Nil for a mode this build does not know: the meta line goes missing
    /// rather than claiming the wrong settlement rule.
    static func debtMeta(_ debt: Debt) -> String? {
        debt.mode?.title
    }

    static func debtNetAmountWithoutObligations(
        debt: Debt,
        userId: Int,
        totalAmount: Int?,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        // An unknown total and a total of zero are both "no figure to reason
        // from" here, and the previous `> 0` gate already returned nil for the
        // second, so nil simply joins it.
        guard let totalAmount, totalAmount > 0 else { return nil }
        if debt.isCreditor(userId) { return totalAmount }
        // A nil `participants` is not evidence that this user owes the whole
        // total — it is the absence of evidence, and it must be treated exactly
        // like a participant list this user is not in. Returning `-totalAmount`
        // unconditionally bypassed `allowNonParticipantFallback: false`, so
        // every non-creditor member of a group chat — non-participants and
        // participants who had not accepted yet alike — was told they owed the
        // FULL debt total and offered a Pay button prefilled with it.
        guard let participants = debt.participants else {
            return allowNonParticipantFallback ? -totalAmount : nil
        }
        if let match = participants.first(where: { $0.userId == userId }),
           let planned = parseAmount(match.plannedAmount) {
            return -planned
        }
        return allowNonParticipantFallback ? -totalAmount : nil
    }

    static func expenseNetAmount(
        expense: Expense,
        userId: Int,
        displayAmount: Int,
        shareAmount: Int?
    ) -> Int? {
        if let obligations = expense.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        guard displayAmount > 0, let shareAmount else { return nil }
        // Obligations are only created once each participant accepts, so this
        // branch is what renders through the entire DRAFT -> APPROVAL_PENDING
        // window. `paid_by_user_id` is the person who actually fronted the cash
        // and is owed it back; `creator_id` is merely whoever typed the expense
        // in, and the two are routinely different. Fall back to the creator so
        // rows that predate paid_by_user_id keep their previous reading.
        let payerId = expense.paidByUserId ?? expense.creatorId
        return payerId == userId ? displayAmount - shareAmount : -shareAmount
    }

    static func debtNetAmount(
        debt: Debt,
        userId: Int,
        totalAmount: Int?,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        if let obligations = debt.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        return debtNetAmountWithoutObligations(
            debt: debt,
            userId: userId,
            totalAmount: totalAmount,
            allowNonParticipantFallback: allowNonParticipantFallback
        )
    }

    static func pairExpenseShareAmount(
        expense: Expense,
        userId: Int,
        displayAmount: Int
    ) -> Int? {
        guard displayAmount > 0 else { return nil }

        if let participants = expense.participants, !participants.isEmpty {
            if let shareAmount = explicitExpenseShareAmount(expense: expense, userId: userId) {
                return shareAmount
            }
            // Only an equal split can be safely derived without authoritative per-user
            // shares. For a custom split, an even division would show the wrong number,
            // so return nil and let the server-side pay preview supply the real amount.
            guard expense.splitType == .equal else { return nil }
            return displayAmount / participants.count
        }

        guard expense.splitType == .equal else { return nil }
        return displayAmount / 2
    }

    static func groupExpenseShareAmount(
        expense: Expense,
        userId: Int,
        displayAmount: Int,
        participantUserIds: [Int]
    ) -> Int? {
        guard displayAmount > 0 else { return nil }

        let uniqueParticipantIds = Set(MoneyChatParticipantSupport.uniqueUserIds(participantUserIds))

        if let participants = expense.participants, !participants.isEmpty {
            if let shareAmount = explicitExpenseShareAmount(expense: expense, userId: userId) {
                return shareAmount
            }

            guard uniqueParticipantIds.contains(userId) else { return nil }
            // Custom splits cannot be derived by even division without authoritative shares.
            guard expense.splitType == .equal else { return nil }
            return displayAmount / max(uniqueParticipantIds.count, 2)
        }

        guard uniqueParticipantIds.contains(userId) || expense.creatorId == userId else { return nil }
        guard expense.splitType == .equal else { return nil }
        return displayAmount / max(uniqueParticipantIds.count, 2)
    }

    private static func explicitExpenseShareAmount(expense: Expense, userId: Int) -> Int? {
        expense.participants?
            .first(where: { $0.userId == userId })?
            .shareAmount
    }
}
