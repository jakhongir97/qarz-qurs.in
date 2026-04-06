import Foundation

struct DebtParticipantOption: Identifiable, Equatable {
    let id: Int
    let title: String
}

enum ChatIntentSheetSupport {
    static func currencyOptions(from supportedCurrencyCodesStorage: String) -> [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
    }

    static func amountText(from amount: Int) -> String {
        guard amount > 0 else { return "" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: amount)) ?? String(amount)
    }

    static func parsedAmount(from rawText: String) -> Int {
        Int(rawText.filter(\.isNumber)) ?? 0
    }

    static func nonCurrentMembers(
        from members: [GroupMember],
        currentUserId: Int?
    ) -> [GroupMember] {
        guard let currentUserId else { return members }
        return members.filter { $0.userId != currentUserId }
    }

    static func participantOptions(
        from members: [GroupMember],
        currentUserId: Int?,
        displayName: (Int) -> String
    ) -> [DebtParticipantOption] {
        nonCurrentMembers(from: members, currentUserId: currentUserId).map {
            DebtParticipantOption(id: $0.userId, title: displayName($0.userId))
        }
    }

    static func debtParticipantOptions(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?,
        displayName: (Int) -> String
    ) -> [DebtParticipantOption] {
        debtParticipantCandidateIds(intent: intent, members: members, currentUserId: currentUserId).map {
            DebtParticipantOption(id: $0, title: displayName($0))
        }
    }

    static func customAmountParticipantOptions(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?,
        displayName: (Int) -> String
    ) -> [DebtParticipantOption] {
        if intent.type == .expense {
            return expenseCustomParticipantIds(
                intent: intent,
                members: members,
                currentUserId: currentUserId
            ).map { DebtParticipantOption(id: $0, title: displayName($0)) }
        }

        let selectedIds = selectedDebtParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
        return debtParticipantOptions(
            intent: intent,
            members: members,
            currentUserId: currentUserId,
            displayName: displayName
        ).filter { selectedIds.contains($0.id) }
    }

    static func counterpartyLabel(for intent: ChatIntent) -> String {
        intent.counterpartyName ?? "not_selected".localized
    }

    static func borrowerLabel(for intent: ChatIntent) -> String {
        intent.isBorrowerCurrentUser
            ? "you".localized
            : counterpartyLabel(for: intent)
    }

    static func expenseCustomShareTotalMatches(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Bool {
        guard intent.type == .expense, intent.debtSplitType == .custom else { return true }
        guard intent.amount > 0 else { return false }

        let participantIds = expenseCustomParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
        guard !participantIds.isEmpty else { return false }

        let customAmounts = participantIds.compactMap { intent.debtCustomAmounts[$0] }
        guard customAmounts.count == participantIds.count else { return false }
        return customAmounts.reduce(0, +) == intent.amount
    }

    static func canSubmit(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Bool {
        if members.isEmpty {
            return true
        }

        if intent.type == .expense {
            let selectedExpenseParticipantIds = selectedExpenseParticipantIds(
                intent: intent,
                members: members,
                currentUserId: currentUserId
            )
            let nonCurrentMembers = nonCurrentMembers(from: members, currentUserId: currentUserId)

            guard nonCurrentMembers.isEmpty || !selectedExpenseParticipantIds.isEmpty else { return false }
            if intent.debtSplitType == .custom {
                let customParticipantIds = expenseCustomParticipantIds(
                    intent: intent,
                    members: members,
                    currentUserId: currentUserId
                )
                let allPositive = customParticipantIds.allSatisfy { (intent.debtCustomAmounts[$0] ?? 0) > 0 }
                return allPositive && expenseCustomShareTotalMatches(
                    intent: intent,
                    members: members,
                    currentUserId: currentUserId
                )
            }
            return true
        }

        let borrowerResolved = intent.isBorrowerCurrentUser
            ? currentUserId != nil
            : intent.counterpartyId != nil
        guard borrowerResolved else { return false }

        let selectedDebtParticipantIds = selectedDebtParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
        guard !selectedDebtParticipantIds.isEmpty else { return false }

        if intent.debtSplitType == .custom {
            return selectedDebtParticipantIds.allSatisfy { (intent.debtCustomAmounts[$0] ?? 0) > 0 }
        }

        return true
    }

    static func ensureCurrencySelection(
        intent: inout ChatIntent,
        preferredPayCurrencyCode: String,
        supportedCurrencyCodesStorage: String
    ) {
        let options = currencyOptions(from: supportedCurrencyCodesStorage)
        if !options.contains(intent.currency) {
            intent.currency = CurrencyPreferences.defaultSelection(
                preferredRaw: preferredPayCurrencyCode,
                supportedRaw: supportedCurrencyCodesStorage
            )
        }
    }

    static func ensureDefaultsForCurrentType(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        if intent.type == .expense {
            ensureDefaultExpenseParticipants(
                intent: &intent,
                members: members,
                currentUserId: currentUserId
            )
        } else {
            ensureDefaultDebtParticipants(
                intent: &intent,
                members: members,
                currentUserId: currentUserId
            )
        }
    }

    static func ensureCustomAmounts(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        if intent.type == .expense {
            ensureCustomExpenseAmounts(
                intent: &intent,
                members: members,
                currentUserId: currentUserId
            )
        } else {
            ensureCustomDebtAmounts(
                intent: &intent,
                members: members,
                currentUserId: currentUserId
            )
        }
    }

    private static func resolvedBorrowerId(intent: ChatIntent, currentUserId: Int?) -> Int? {
        intent.isBorrowerCurrentUser ? currentUserId : intent.counterpartyId
    }

    private static func debtParticipantCandidateIds(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> [Int] {
        var ids = Set(members.map(\.userId))
        if let currentUserId {
            ids.insert(currentUserId)
        }
        if let borrowerId = resolvedBorrowerId(intent: intent, currentUserId: currentUserId) {
            ids.remove(borrowerId)
        }
        return ids.sorted()
    }

    private static func selectedExpenseParticipantIds(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Set<Int> {
        let allowedIds = Set(nonCurrentMembers(from: members, currentUserId: currentUserId).map(\.userId))
        return intent.participantIds.intersection(allowedIds)
    }

    private static func expenseCustomParticipantIds(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> [Int] {
        var ids = selectedExpenseParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
        if let currentUserId {
            ids.insert(currentUserId)
        }
        return Array(ids).sorted()
    }

    private static func selectedDebtParticipantIds(
        intent: ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) -> Set<Int> {
        let allowedIds = Set(debtParticipantCandidateIds(intent: intent, members: members, currentUserId: currentUserId))
        return intent.participantIds.intersection(allowedIds)
    }

    private static func ensureDefaultExpenseParticipants(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        let otherMembers = nonCurrentMembers(from: members, currentUserId: currentUserId)
        let allowed = Set(otherMembers.map(\.userId))
        intent.participantIds = intent.participantIds.intersection(allowed)

        guard !otherMembers.isEmpty else {
            ensureCustomExpenseAmounts(intent: &intent, members: members, currentUserId: currentUserId)
            return
        }

        if selectedExpenseParticipantIds(intent: intent, members: members, currentUserId: currentUserId).isEmpty {
            intent.participantIds = Set(otherMembers.map(\.userId))
        }

        ensureCustomExpenseAmounts(intent: &intent, members: members, currentUserId: currentUserId)
    }

    private static func ensureDefaultDebtParticipants(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        guard !members.isEmpty else { return }

        let otherMembers = nonCurrentMembers(from: members, currentUserId: currentUserId)
        if intent.counterpartyId == nil, let first = otherMembers.first {
            intent.counterpartyId = first.userId
            intent.counterpartyName = first.resolvedFullName
        }

        sanitizeDebtParticipantsForBorrower(intent: &intent, members: members, currentUserId: currentUserId)

        let candidateIds = debtParticipantCandidateIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
        let selectedIds = selectedDebtParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )

        if selectedIds.isEmpty {
            if intent.isBorrowerCurrentUser {
                if let counterpartyId = intent.counterpartyId,
                   candidateIds.contains(counterpartyId) {
                    intent.participantIds = [counterpartyId]
                } else if let first = candidateIds.first {
                    intent.participantIds = [first]
                }
            } else if let currentUserId,
                      candidateIds.contains(currentUserId) {
                intent.participantIds = [currentUserId]
            } else if let first = candidateIds.first {
                intent.participantIds = [first]
            }
        }

        ensureCustomDebtAmounts(intent: &intent, members: members, currentUserId: currentUserId)
    }

    private static func sanitizeDebtParticipantsForBorrower(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        guard intent.type == .debt else { return }
        let allowed = Set(debtParticipantCandidateIds(intent: intent, members: members, currentUserId: currentUserId))
        intent.participantIds = intent.participantIds.intersection(allowed)
        intent.debtCustomAmounts = intent.debtCustomAmounts.filter { allowed.contains($0.key) }
    }

    private static func ensureCustomExpenseAmounts(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        let selectedIds = expenseCustomParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )

        guard intent.debtSplitType == .custom else {
            intent.debtCustomAmounts = intent.debtCustomAmounts.filter { selectedIds.contains($0.key) }
            return
        }

        guard !selectedIds.isEmpty else {
            intent.debtCustomAmounts = [:]
            return
        }

        let defaults = distributeAmount(max(intent.amount, selectedIds.count), across: selectedIds)
        var next = intent.debtCustomAmounts.filter { selectedIds.contains($0.key) && $0.value > 0 }

        for id in selectedIds where (next[id] ?? 0) <= 0 {
            next[id] = defaults[id] ?? 1
        }

        intent.debtCustomAmounts = next
    }

    private static func ensureCustomDebtAmounts(
        intent: inout ChatIntent,
        members: [GroupMember],
        currentUserId: Int?
    ) {
        guard intent.debtSplitType == .custom else {
            intent.debtCustomAmounts = intent.debtCustomAmounts.filter { intent.participantIds.contains($0.key) }
            return
        }

        let selectedIds = selectedDebtParticipantIds(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        ).sorted()

        guard !selectedIds.isEmpty else {
            intent.debtCustomAmounts = [:]
            return
        }

        let defaults = distributeAmount(max(intent.amount, selectedIds.count), across: selectedIds)
        var next = intent.debtCustomAmounts.filter { selectedIds.contains($0.key) && $0.value > 0 }

        for id in selectedIds where (next[id] ?? 0) <= 0 {
            next[id] = defaults[id] ?? 1
        }

        intent.debtCustomAmounts = next
    }

    private static func distributeAmount(_ amount: Int, across participantIds: [Int]) -> [Int: Int] {
        guard !participantIds.isEmpty else { return [:] }
        let base = amount / participantIds.count
        let remainder = amount % participantIds.count
        var result: [Int: Int] = [:]

        for (index, userId) in participantIds.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }

        return result
    }
}
