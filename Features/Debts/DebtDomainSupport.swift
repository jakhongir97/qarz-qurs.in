import Foundation

struct DomainMessageError: Error {
    let message: String
}

struct DebtGroupCreateInput {
    let title: String
    let amountMinor: Int
    /// The user the participants owe. A group debt has no direction — the shape
    /// only ever points one way — so this absolute id is the whole story.
    let creditorId: Int
    let lenderIds: [Int]
    let mode: DebtMode
    let splitType: SplitType
    let customAmountsByLenderId: [Int: String]
    let currencyCode: String
    let period: String?
    let dueDate: String?
    /// §0.0.21, max 2. Inside the hashed content, so this is the ONLY moment
    /// they can be named — there is no edit route that could add one later
    /// without changing the hash the counterparty signed.
    let witnesses: [DebtWitness]
}

struct DebtPairCreateInput {
    let title: String
    let amountMinor: Int
    /// Sent to the server, which derives creditor/debtor from it. Without it the
    /// server silently records THEY_OWE_ME and half the debts are backwards.
    let direction: DebtDirection
    let mode: DebtMode
    let currencyCode: String
    let period: String?
    let dueDate: String?
    /// See `DebtGroupCreateInput.witnesses` — §0.0.21 takes the same array on
    /// both create routes.
    let witnesses: [DebtWitness]
}

enum DebtCreationSupport {
    static func validateGroupInput(
        title: String,
        amount: String,
        creditorId: Int,
        lenderIds: [Int],
        mode: DebtMode,
        splitType: SplitType,
        customAmountsByLenderId: [Int: String],
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil,
        witnesses: [DebtWitness] = []
    ) -> Result<DebtGroupCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty, !lenderIds.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_lender_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        let normalizedCurrency = MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
        // Every figure below is checked against what the currency can express, not
        // against a bare storage minor unit — a UZS tiyin is `422
        // amount.sub_unit_not_allowed` (`Money.php:154-171`).
        let step = MoneyCodec.minorStep(for: normalizedCurrency)

        let uniqueLenderIds = Array(Set(lenderIds.filter { $0 != creditorId })).sorted()
        guard !uniqueLenderIds.isEmpty else {
            return .failure(DomainMessageError(message: "borrower_cannot_be_participant".localized))
        }

        switch splitType {
        case .equal:
            // Each lender must end up with at least one *legal* unit. The old
            // floor was one storage minor unit, so a 3-tiyin UZS total across
            // three lenders passed here and came back 422 from the server.
            if sanitizedAmount < uniqueLenderIds.count * step {
                return .failure(DomainMessageError(message: "amount_too_small_equal".localized))
            }
            // The EQUAL wire shape carries ONE `per_member_amount` for everybody
            // and explicitly *prohibits* `participants.*.planned_amount`
            // (`app/Http/Requests/Api/Debts/CreateDebtRequest.php:60-74`), so an
            // equal split only exists when the total divides into identical legal
            // shares. Dividing by the lender count alone was not enough: 100 000
            // soʻm / 3 is 10 000 000 minor units, which is divisible by nothing
            // useful and yielded "33333.34".
            if sanitizedAmount % (uniqueLenderIds.count * step) != 0 {
                return .failure(DomainMessageError(message: "equal_split_divide_evenly".localized))
            }
        case .custom:
            guard !customAmountsByLenderId.isEmpty else {
                return .failure(DomainMessageError(message: "enter_custom_amounts".localized))
            }

            var filteredCustomAmounts: [Int: String] = [:]
            var customSum = 0
            for lenderId in uniqueLenderIds {
                let cleaned = customAmountsByLenderId[lenderId]?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard let cleaned,
                      let parsed = MoneyCodec.minorUnits(fromMajorString: cleaned),
                      parsed > 0 else {
                    return .failure(DomainMessageError(message: "custom_amount_invalid".localized))
                }
                filteredCustomAmounts[lenderId] = cleaned
                customSum += parsed
            }

            guard customSum == sanitizedAmount else {
                return .failure(DomainMessageError(message: "custom_amounts_total_mismatch".localized))
            }

            return .success(
                DebtGroupCreateInput(
                    title: normalizedTitle,
                    amountMinor: sanitizedAmount,
                    creditorId: creditorId,
                    lenderIds: uniqueLenderIds,
                    mode: mode,
                    splitType: splitType,
                    customAmountsByLenderId: filteredCustomAmounts,
                    currencyCode: normalizedCurrency,
                    period: trimmedOptional(period),
                    dueDate: trimmedOptional(dueDate),
                    witnesses: normalizedWitnesses(witnesses)
                )
            )
        }

        return .success(
            DebtGroupCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                creditorId: creditorId,
                lenderIds: uniqueLenderIds,
                mode: mode,
                splitType: splitType,
                customAmountsByLenderId: [:],
                currencyCode: normalizedCurrency,
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate),
                witnesses: normalizedWitnesses(witnesses)
            )
        )
    }

    static func validatePairInput(
        title: String,
        amount: String,
        direction: DebtDirection,
        mode: DebtMode,
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil,
        witnesses: [DebtWitness] = []
    ) -> Result<DebtPairCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        return .success(
            DebtPairCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                direction: direction,
                mode: mode,
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate),
                witnesses: normalizedWitnesses(witnesses)
            )
        )
    }

    static func buildGroupRequest(from input: DebtGroupCreateInput, note: String?) -> Encodable {
        let step = MoneyCodec.minorStep(for: input.currencyCode)

        if input.splitType == .equal {
            let count = input.lenderIds.count
            // `validateGroupInput` has already refused a total that does not
            // divide into identical legal shares, so this division is exact. The
            // floor onto `step` stays as the belt-and-braces for any future
            // caller that reaches `buildGroupRequest` directly: a bare
            // `amountMinor / count` is what emitted "33333.34" for UZS, which
            // `CreateDebtRequest::passedValidation` (`CreateDebtRequest.php:99-120`)
            // answers with 422 `amount.sub_unit_not_allowed`.
            let perMemberAmount = max((input.amountMinor / count / step) * step, step)
            return CreateDebtEqualRequest(
                title: input.title,
                note: trimmedOptional(note),
                creditorId: input.creditorId,
                mode: input.mode.rawValue,
                splitType: input.splitType.rawValue,
                perMemberAmount: MoneyCodec.decimalString(fromMinorUnits: perMemberAmount),
                currencyCode: input.currencyCode,
                period: input.period,
                dueDate: input.dueDate,
                participants: input.lenderIds,
                witnesses: input.witnesses.isEmpty ? nil : input.witnesses
            )
        }

        let defaultSplit = distributeAmount(
            input.amountMinor,
            across: input.lenderIds,
            minorStep: step
        )
        let participants = input.lenderIds.map { userId in
            let customMinorAmount = input.customAmountsByLenderId[userId]
                .flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
            // The *derived* fallback share is floored onto one legal unit rather
            // than one storage minor unit: a "0.01" fallback is an unpayable
            // tiyin under UZS, where the server's `min:0.01`
            // (`CreateDebtRequest.php:90`) is checked and then handed to
            // `Money::toMinor` for the currency.
            //
            // A figure the user actually typed is passed through untouched.
            // Rounding it up to the next whole soʻm here would silently change
            // one lender's money by up to a som and leave the request disagreeing
            // with the total the form validated; letting the server answer 422
            // `amount.sub_unit_not_allowed` is the honest outcome, and
            // `validateGroupInput` has already refused anything at or below zero.
            let fallbackShare = max(defaultSplit[userId] ?? 0, step)
            let plannedAmount = customMinorAmount.map { max($0, 1) } ?? fallbackShare
            return DebtPlannedParticipant(
                userId: userId,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: plannedAmount)
            )
        }

        return CreateDebtCustomRequest(
            title: input.title,
            note: trimmedOptional(note),
            creditorId: input.creditorId,
            mode: input.mode.rawValue,
            splitType: input.splitType.rawValue,
            currencyCode: input.currencyCode,
            period: input.period,
            dueDate: input.dueDate,
            participants: participants,
            witnesses: input.witnesses.isEmpty ? nil : input.witnesses
        )
    }

    static func buildPairRequest(from input: DebtPairCreateInput, note: String?) -> CreatePairDebtRequest {
        CreatePairDebtRequest(
            title: input.title,
            amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            note: trimmedOptional(note),
            currencyCode: input.currencyCode,
            period: input.period,
            dueDate: input.dueDate,
            mode: input.mode.rawValue,
            direction: input.direction,
            legalizationRequested: true,
            witnesses: input.witnesses.isEmpty ? nil : input.witnesses
        )
    }

    /// Puts the witness array into the shape §0.0.21 accepts, in the one place
    /// every create route passes through.
    ///
    /// Three rules, all of them the server's: `name` is required, so a row that
    /// carries only a phone is dropped rather than sent to earn a 422 on a
    /// finished form; `name` is `max:120`, clamped with `ComposerTextClamp` so
    /// the count matches Laravel's `mb_strlen` on code points; and the array is
    /// `max:2`, hard-truncated here because the array is inside the hashed
    /// content and a rejected create cannot be silently re-tried with fewer.
    static func normalizedWitnesses(_ witnesses: [DebtWitness]) -> [DebtWitness] {
        witnesses.compactMap { witness -> DebtWitness? in
            let name = ComposerTextClamp.clamped(
                witness.name.trimmingCharacters(in: .whitespacesAndNewlines),
                to: DebtWitness.nameLimit
            )
            guard !name.isEmpty else { return nil }
            return DebtWitness(name: name, phone: trimmedOptional(witness.phone))
        }
        .prefix(DebtWitness.maxCount)
        .map { $0 }
    }

    static func trimmedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Even split with the remainder spread one *legal* unit at a time over the
    /// first participants. The create form previews the same numbers it sends.
    ///
    /// - Parameter minorStep: `MoneyCodec.minorStep(for:)` — the currency's own
    ///   smallest expressible amount in storage minor units. It is required, not
    ///   defaulted, because a silent `1` is exactly the bug this fixes: dividing
    ///   10 000 000 (100 000 soʻm) across three lenders in raw minor units gave
    ///   3 333 334 / 3 333 333 / 3 333 333, i.e. "33333.34"/"33333.33", and
    ///   `Money::toMinor` (`app/Domain/Shared/Support/Money.php:154-171`) answers
    ///   a UZS tiyin with `422 amount.sub_unit_not_allowed`.
    ///
    /// The division happens in whole steps and is only converted back at the end,
    /// so no share can land between two figures the currency can express. A total
    /// carrying a sub-step residue (which the amount field's `MoneyInput.sanitize`
    /// pass already prevents) loses that residue here rather than smearing an
    /// unpayable fraction across every participant.
    static func distributeAmount(
        _ amount: Int,
        across participantIds: [Int],
        minorStep: Int
    ) -> [Int: Int] {
        guard !participantIds.isEmpty else { return [:] }
        let step = max(minorStep, 1)
        let steps = amount / step
        let base = steps / participantIds.count
        let remainderSteps = steps % participantIds.count
        var result: [Int: Int] = [:]
        for (index, userId) in participantIds.enumerated() {
            result[userId] = (base + (index < remainderSteps ? 1 : 0)) * step
        }
        return result
    }
}

private struct CreateDebtEqualRequest: Encodable {
    let title: String
    let note: String?
    let creditorId: Int
    let mode: Int
    let splitType: Int
    let perMemberAmount: String
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let participants: [Int]
    /// Omitted entirely when empty. §0.0.21's array is inside the HASHED
    /// content, so `"witnesses": []` and no key at all are not obviously the
    /// same input to the hasher — sending nothing is the shape a debt without
    /// witnesses has always had.
    let witnesses: [DebtWitness]?

    enum CodingKeys: String, CodingKey {
        case title, note, mode, period, participants, witnesses
        case dueDate = "due_date"
        case creditorId = "creditor_id"
        case splitType = "split_type"
        case perMemberAmount = "per_member_amount"
        case currencyCode = "currency_code"
    }
}

private struct DebtPlannedParticipant: Encodable {
    let userId: Int
    let plannedAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
    }
}

private struct CreateDebtCustomRequest: Encodable {
    let title: String
    let note: String?
    let creditorId: Int
    let mode: Int
    let splitType: Int
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let participants: [DebtPlannedParticipant]
    /// See `CreateDebtEqualRequest.witnesses`.
    let witnesses: [DebtWitness]?

    enum CodingKeys: String, CodingKey {
        case title, note, mode, period, participants, witnesses
        case dueDate = "due_date"
        case creditorId = "creditor_id"
        case splitType = "split_type"
        case currencyCode = "currency_code"
    }
}

struct CreatePairDebtRequest: Codable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let mode: Int
    /// Always sent. The server defaults an omitted direction to THEY_OWE_ME, so
    /// leaving it off records every "I owe them" debt the wrong way round.
    let direction: DebtDirection
    /// Always `true`, so a 1:1 debt is marked exactly like the group one.
    ///
    /// `CreateDebtAction.php:130` passes `legalizationRequested: true` for every
    /// group debt with no client say in it, while the pair route only turns it on
    /// for a request that asks (`CreatePairDebtController.php:90`) — and this
    /// client never asked. The two paths then produced different acceptance
    /// documents for the same act, and the difference surfaced only at signing
    /// time. `true` is accepted under both of the route's validation shapes
    /// (`['sometimes','accepted']` when the pair flag forces it,
    /// `['sometimes','boolean']` otherwise); only `false` would 422 under the
    /// forced shape, which is why the field is a constant rather than a toggle.
    let legalizationRequested: Bool
    /// See `CreateDebtEqualRequest.witnesses`. §0.0.21 takes the same array on
    /// the pair route.
    let witnesses: [DebtWitness]?

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period, mode, direction, witnesses
        case dueDate = "due_date"
        case currencyCode = "currency_code"
        case legalizationRequested = "legalization_requested"
    }
}
