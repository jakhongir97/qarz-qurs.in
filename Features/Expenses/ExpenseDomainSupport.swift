import Foundation

enum ExpenseAmountPresentationSupport {
    static func primaryAmountText(for expense: Expense) -> String {
        amountText(expense.plannedAmount, currencyCode: expense.currencyCode)
    }

    static func amountText(_ amount: Int, currencyCode: String?) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
        )
    }
}

struct ExpenseCreateInput {
    let title: String
    let amountMinor: Int
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let selectedCustomSharesMinorByUserId: [Int: Int]
    let bundleId: Int?
    let currencyCode: String
    let period: String?
    let dueDate: String?
    /// Free text, `nullable|string` on both create endpoints
    /// (`CreatePairExpenseController.php:35`, `CreateExpenseController.php:140`).
    /// It is copied onto the acceptance document participants sign
    /// (`BuildObligationAcceptanceDocumentAction.php:172`), so it is the only place
    /// an expense can say what it was actually for beyond its title — the same
    /// context a debt has carried since its forms offered the field.
    let note: String?
    let paidByUserId: Int?
}

enum ExpenseCreationSupport {
    static func validateInput(
        scope: ScopeContext,
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String],
        bundleId: Int?,
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil,
        note: String? = nil,
        paidByUserId: Int? = nil
    ) -> Result<ExpenseCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        let uniqueParticipants = Array(Set(participants)).sorted()
        if case .group = scope, uniqueParticipants.isEmpty {
            return .failure(DomainMessageError(message: "select_participant".localized))
        }

        let cleanedCustomShares = customSharesByUserId.reduce(into: [Int: String]()) { partialResult, entry in
            let cleaned = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[entry.key] = cleaned
        }

        // MON-1 / NEW-MON-C. The debt path has refused this since
        // DebtDomainSupport.swift:84-86; the expense path never did. An equal
        // split whose total is not a whole multiple of
        // `participants.count * minorStep` leaves a sub-unit residual: in UZS
        // that share renders "0 soʻm" and cannot be cleared by any
        // per-obligation flow, only by the scope-wide "Pay all". Refusing here
        // is what makes the preview at CreateExpenseView exact by construction.
        if splitType == .equal, !uniqueParticipants.isEmpty {
            let step = max(MoneyCodec.minorStep(for: currencyCode), 1)
            if sanitizedAmount % (uniqueParticipants.count * step) != 0 {
                return .failure(
                    DomainMessageError(message: "equal_split_divide_evenly_participants".localized)
                )
            }
        }

        var selectedCustomSharesMinorByUserId: [Int: Int] = [:]
        if splitType == .custom {
            guard !customSharesByUserId.isEmpty else {
                return .failure(DomainMessageError(message: "enter_custom_shares".localized))
            }

            for participantId in uniqueParticipants {
                guard let raw = cleanedCustomShares[participantId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return .failure(DomainMessageError(message: "custom_share_invalid".localized))
                }
                selectedCustomSharesMinorByUserId[participantId] = parsed
            }

            let customTotal = selectedCustomSharesMinorByUserId.values.reduce(0, +)
            guard customTotal == sanitizedAmount else {
                return .failure(DomainMessageError(message: "error_custom_shares_total".localized))
            }
        }

        return .success(
            ExpenseCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                splitType: splitType,
                participants: uniqueParticipants,
                customSharesByUserId: cleanedCustomShares,
                selectedCustomSharesMinorByUserId: selectedCustomSharesMinorByUserId,
                bundleId: bundleId,
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate),
                note: trimmedOptional(note),
                paidByUserId: paidByUserId
            )
        )
    }

    static func buildGroupRequest(from input: ExpenseCreateInput) -> Encodable {
        if input.splitType == .custom {
            let shareParticipants: [ExpenseShareParticipant] = input.participants.compactMap { participantId in
                guard let shareMinor = input.selectedCustomSharesMinorByUserId[participantId] else { return nil }
                return ExpenseShareParticipant(
                    userId: participantId,
                    shareAmount: MoneyCodec.decimalString(fromMinorUnits: shareMinor)
                )
            }
            return CreateExpenseCustomRequest(
                title: input.title,
                note: input.note,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
                currencyCode: input.currencyCode,
                splitType: input.splitType.rawValue,
                participants: shareParticipants,
                bundleId: input.bundleId,
                period: input.period,
                dueDate: input.dueDate,
                paidByUserId: input.paidByUserId
            )
        }

        return CreateExpenseEqualRequest(
            title: input.title,
            note: input.note,
            plannedAmount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            currencyCode: input.currencyCode,
            splitType: input.splitType.rawValue,
            participants: input.participants,
            bundleId: input.bundleId,
            period: input.period,
            dueDate: input.dueDate,
            paidByUserId: input.paidByUserId
        )
    }

    static func buildPairRequest(
        from input: ExpenseCreateInput,
        pairUsers: [PairUser]
    ) throws -> Encodable {
        if input.splitType == .equal {
            return CreatePairExpenseRequest(
                title: input.title,
                amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
                note: input.note,
                currencyCode: input.currencyCode,
                splitType: input.splitType.rawValue,
                period: input.period,
                dueDate: input.dueDate,
                paidByUserId: input.paidByUserId
            )
        }

        let userIds = Array(Set(pairUsers.map(\.id))).sorted()
        guard userIds.count == 2 else {
            throw pairBuildError("pair_split_both".localized)
        }

        let shares: [Int: Int]
        if input.customSharesByUserId.isEmpty {
            shares = distributeAmount(
                input.amountMinor,
                across: userIds,
                minorStep: MoneyCodec.minorStep(for: input.currencyCode)
            )
        } else {
            guard userIds.allSatisfy({ input.customSharesByUserId.keys.contains($0) }) else {
                throw pairBuildError("pair_split_inclusive".localized)
            }

            var parsed: [Int: Int] = [:]
            var totalCustom = 0
            for (userId, raw) in input.customSharesByUserId {
                guard let value = MoneyCodec.minorUnits(fromMajorString: raw), value > 0 else {
                    throw pairBuildError("custom_share_invalid".localized)
                }
                parsed[userId] = value
                totalCustom += value
            }

            guard totalCustom == input.amountMinor else {
                throw pairBuildError("custom_share_sum_mismatch".localized)
            }
            shares = parsed
        }

        let shareParticipants = userIds.map {
            ExpenseShareParticipant(
                userId: $0,
                shareAmount: MoneyCodec.decimalString(fromMinorUnits: shares[$0] ?? 0)
            )
        }

        return CreatePairExpenseCustomRequest(
            title: input.title,
            amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            note: input.note,
            currencyCode: input.currencyCode,
            splitType: input.splitType.rawValue,
            participants: shareParticipants,
            period: input.period,
            dueDate: input.dueDate,
            paidByUserId: input.paidByUserId
        )
    }

    /// Wraps a create body with the three fields a reviewed create quotes back
    /// (handoff §0.0.2b).
    ///
    /// The base body is left exactly as it was — same struct, same keys, same
    /// omissions — because the review endpoint takes *the create body for that
    /// scope, minus the review fields*, so the two calls must serialize the
    /// identical terms. Anything else and the document the user signed would
    /// describe a split the create did not send.
    ///
    /// Both encoders write into the same `Encoder`, which is how the review keys
    /// join the base object rather than nesting under one.
    static func reviewed(_ base: any Encodable, with review: ExpenseReviewCommitment) -> any Encodable {
        ReviewedExpenseCreateRequest(base: base, review: review)
    }

    static func prunedParticipantOverrides(
        overrides: [Int: [Int]],
        expenses: [Expense]
    ) -> [Int: [Int]] {
        guard !overrides.isEmpty else { return overrides }

        let decodedParticipantsByExpenseId = Dictionary(uniqueKeysWithValues: expenses.map { expense in
            (expense.id, Set(expense.participants?.map(\.userId) ?? []))
        })

        return overrides.filter { expenseId, overrideIds in
            guard let decodedIds = decodedParticipantsByExpenseId[expenseId] else { return false }
            return decodedIds.isEmpty || !decodedIds.isSuperset(of: Set(overrideIds))
        }
    }

    /// Splits in whole settleable steps, not raw minor units.
    ///
    /// Dividing raw minor units hands a zero-decimal currency a share carrying a
    /// sub-unit remainder — a UZS obligation of 3 tiyin, which renders "0 soʻm"
    /// and cannot be paid through any per-obligation flow. This is the same bug
    /// already fixed in the debt path; the implementation is
    /// DebtDomainSupport.swift:278-292 with the parameter name matched.
    ///
    /// Non-private because the Custom shares card prefills from it: the only
    /// workaround for an indivisible equal split was Custom, where the user did
    /// the long division themselves (100 000 / 3 = 33 334 + 33 333 + 33 333) with
    /// the CTA dead until the shares summed to the soʻm. This is the arithmetic
    /// that already produces exactly those figures.
    static func distributeAmount(
        _ amount: Int,
        across participants: [Int],
        minorStep: Int
    ) -> [Int: Int] {
        guard !participants.isEmpty else { return [:] }
        let step = max(minorStep, 1)
        let steps = amount / step
        let base = steps / participants.count
        let remainderSteps = steps % participants.count
        var result: [Int: Int] = [:]
        for (index, userId) in participants.enumerated() {
            result[userId] = (base + (index < remainderSteps ? 1 : 0)) * step
        }
        return result
    }

    /// A locally authored, already-localized refusal — the four pair custom-split
    /// guards above. It must NOT travel as a plain `NSError`: `ErrorMessageResolver`
    /// deliberately replaces anything it cannot type-match with the one generic
    /// sentence (so foreign server prose can never leak), which silently swapped
    /// every one of these precise messages for "something went wrong". Callers
    /// surface `DomainMessageError.message` verbatim, exactly as they already do
    /// for the validation failures `validateInput` returns.
    private static func pairBuildError(_ description: String) -> DomainMessageError {
        DomainMessageError(message: description)
    }

    private static func trimmedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}

/// A create body plus its review commitment, flattened into one JSON object.
///
/// Not a struct with a copy of every create field: there are four create shapes
/// (group/pair × equal/custom) and duplicating them would be four more places
/// for the reviewed body to drift from the reviewed one.
private struct ReviewedExpenseCreateRequest: Encodable {
    let base: any Encodable
    let review: ExpenseReviewCommitment

    func encode(to encoder: Encoder) throws {
        try base.encode(to: encoder)
        var container = encoder.container(keyedBy: ExpenseReviewCommitmentKey.self)
        try review.encode(into: &container)
    }
}

struct ExpensePayloadResponse: Decodable {
    let data: Expense

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(Expense.self, forKey: .data)
        } else {
            data = try Expense(from: decoder)
        }
    }
}

private struct CreateExpenseEqualRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let currencyCode: String
    let splitType: Int
    let participants: [Int]
    let bundleId: Int?
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, period, participants
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case bundleId = "bundle_id"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

/// A custom split's per-person amount. The live group and pair create validators
/// both require `participants.*.share_amount`, while the integration handoff
/// documents the same number as `planned_amount`. Both keys are written: the
/// validators whitelist their own key and drop the other, so the duplicate costs
/// nothing today and keeps the request valid if the server side is renamed.
private struct ExpenseShareParticipant: Encodable {
    let userId: Int
    let shareAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case shareAmount = "share_amount"
        case plannedAmount = "planned_amount"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)
        try container.encode(shareAmount, forKey: .shareAmount)
        try container.encode(shareAmount, forKey: .plannedAmount)
    }
}

private struct CreateExpenseCustomRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let bundleId: Int?
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, period, participants
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case bundleId = "bundle_id"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

private struct CreatePairExpenseRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

private struct CreatePairExpenseCustomRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period, participants
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}
