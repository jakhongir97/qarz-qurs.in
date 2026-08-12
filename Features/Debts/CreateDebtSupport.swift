import Foundation

/// One editable witness row (§0.0.21 / §13).
///
/// A separate type from the wire's `DebtWitness` because a form row exists
/// before it is valid — the user taps "Add a witness" and gets two empty
/// fields — and because SwiftUI needs a stable identity to keep focus while the
/// list is edited. `DebtWitness` is what a *complete* row becomes on the way to
/// the request; this is what a half-typed one is.
struct DebtWitnessDraft: Identifiable, Equatable {
    let id: UUID
    var name: String
    var phone: String

    init(id: UUID = UUID(), name: String = "", phone: String = "") {
        self.id = id
        self.name = name
        self.phone = phone
    }

    var normalizedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedPhone: String {
        phone.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Untouched rows are dropped rather than refused: an empty row is somebody
    /// who tapped Add and changed their mind, not an error.
    var isEmpty: Bool {
        normalizedName.isEmpty && normalizedPhone.isEmpty
    }

    /// A phone with no name. The server's `name` is required, so this row cannot
    /// travel — and dropping it silently would delete a line the creator meant
    /// to put inside a signed document.
    var isNameMissing: Bool {
        normalizedName.isEmpty && !normalizedPhone.isEmpty
    }

    var wireValue: DebtWitness? {
        guard !normalizedName.isEmpty else { return nil }
        return DebtWitness(
            name: normalizedName,
            phone: normalizedPhone.isEmpty ? nil : normalizedPhone
        )
    }
}

/// The witness rules every debt composer shares, kept off the drafts so the
/// pair form and the group form cannot drift apart on a field that is inside
/// the hashed content.
enum DebtWitnessDrafting {
    static func canAdd(_ rows: [DebtWitnessDraft]) -> Bool {
        rows.count < DebtWitness.maxCount
    }

    /// Nil while the section is fine. Only ever complains about a row that has
    /// something in it — see `DebtWitnessDraft.isNameMissing`.
    static func validationMessage(for rows: [DebtWitnessDraft]) -> String? {
        rows.contains(where: \.isNameMissing) ? "debt_witness_name_required".localized : nil
    }

    static func wireValues(from rows: [DebtWitnessDraft]) -> [DebtWitness] {
        rows.filter { !$0.isEmpty }.compactMap(\.wireValue)
    }

    static func hasContent(_ rows: [DebtWitnessDraft]) -> Bool {
        rows.contains { !$0.isEmpty }
    }
}

struct CreateGroupDebtDraft: Equatable {
    var title: String = ""
    /// COLLECT_ONLY is the mode that models an ordinary loan or collection: they
    /// pay this amount and the debt closes. REPAY_EXACT additionally opens an
    /// equal obligation back against the *lender* once it is repaid, so it must
    /// be an explicit choice — `mode` is required server-side with no default,
    /// which made this client-side default the value that actually persisted.
    var mode: DebtMode = .collectOnly
    var splitType: SplitType = .equal
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    /// The hero holds the figure a borrower actually knows — the total they
    /// took — and the per-member share is derived from it, never the reverse.
    var totalAmount: String = ""
    var note: String = ""
    var period: String = ""
    var dueDate: String = ""
    /// The group member the participants will owe. `nil` means the form's author,
    /// which is what this form used to hardcode: `creditor_id` was
    /// `appState.currentUser?.id` with no control anywhere, so "Aziz paid for Bek's
    /// share" could only be recorded by Aziz, on his own phone.
    /// `CreateDebtRequest.php:50` takes any existing user and
    /// `CreateDebtAction.assertGroupMember` only asserts group membership, so the
    /// limit was purely this client's.
    var creditorId: Int? = nil
    /// The form's author, seeded by the view because a draft cannot read
    /// `AppState`. `creditorId == nil` is the "author" convention above, so
    /// without this the draft could not name the person it had just made
    /// creditor — and selecting "Siz / You" therefore left the author ticked as
    /// a debtor of their own debt, a ghost every preview divided by and every
    /// request dropped.
    var authorUserId: Int? = nil
    var selectedMemberIds: Set<Int> = []
    var customAmountInputs: [Int: String] = [:]
    /// Whether the creditor choice on screen actually took somebody OUT of the
    /// debtor list. Only the picker's own mutator resets it, so the caption that
    /// explains the removal survives the re-render the removal itself causes.
    var didExcludeCreditorFromDebtors: Bool = false
    /// §0.0.21's attestation lines, max 2. Create-only: the array is inside the
    /// hashed content, so there is no later screen that may offer to change it.
    var witnesses: [DebtWitnessDraft] = []

    /// Who the request will name as creditor: the picker's choice, or the author
    /// when it is untouched.
    ///
    /// Everything on this form has to agree with THIS id, not with `creditorId`
    /// alone: the wire drops the creditor from the participants
    /// (`submission(creditorId:)`, `validateGroupInput`), so a creditor still
    /// sitting in `selectedMemberIds` previews a split across one more head than
    /// the debt is actually written for — each debtor signs for double on a
    /// two-way split.
    var resolvedCreditorId: Int? {
        creditorId ?? authorUserId
    }

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedLenderIds: [Int] {
        Array(selectedMemberIds).sorted()
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !totalAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        creditorId != nil ||
        !selectedMemberIds.isEmpty ||
        !customAmountInputs.isEmpty ||
        DebtWitnessDrafting.hasContent(witnesses)
    }

    /// The witness section's own refusal, kept separate from `isFormValid` so a
    /// half-typed witness row explains itself rather than greying the CTA with
    /// no reason given.
    var witnessValidationMessage: String? {
        DebtWitnessDrafting.validationMessage(for: witnesses)
    }

    /// The smallest amount this draft's currency can actually express, in storage
    /// minor units (`MoneyCodec.minorStep(for:)`, mirroring `Money::minorStep()`).
    /// Every split figure on this screen is a multiple of it.
    var minorStep: Int {
        MoneyCodec.minorStep(for: currencyCode)
    }

    var totalAmountForRequestMinor: Int? {
        guard !selectedMemberIds.isEmpty else { return nil }

        switch splitType {
        case .equal:
            // Every lender has to end up with at least one *legal* unit of the
            // currency, which is also the floor the create endpoint enforces.
            // One storage minor unit is a UZS tiyin: unpayable in cash and
            // rejected with `422 amount.sub_unit_not_allowed`
            // (`app/Domain/Shared/Support/Money.php:154-171`).
            guard let totalMinor = MoneyCodec.minorUnits(fromMajorString: totalAmount),
                  totalMinor >= selectedMemberIds.count * minorStep else {
                return nil
            }
            // Quantized onto the currency's own unit so every figure derived
            // from it — the per-member split, the submitted total, the
            // remainder test — agrees to the last unit. Under a two-decimal
            // currency `minorStep` is 1 and this is a no-op; under UZS it drops
            // a tiyin the field's `MoneyInput.sanitize` pass already prevents
            // from being typed. Without it `perMemberSplitMinor` could sum to
            // less than the total and the custom submission would fail its own
            // `custom_amounts_total_mismatch` check.
            return (totalMinor / minorStep) * minorStep
        case .custom:
            var total = 0
            for lenderId in selectedLenderIds {
                guard let raw = customAmountInputs[lenderId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return nil
                }
                total += parsed
            }
            return total > 0 ? total : nil
        }
    }

    /// The hero's read-only face in custom split: grouped digits only, because
    /// the field renders the currency word as its own trailing unit.
    var totalAmountDigitsText: String {
        guard let amountMinor = totalAmountForRequestMinor else { return "0" }
        return PayFlowAmountFormatting.grouped(MoneyCodec.inputString(fromMinorUnits: amountMinor))
    }

    /// Even split of the total across lenders, the remainder spread one *legal*
    /// unit at a time — the same rule the custom path already uses — so a total
    /// that does not divide evenly still produces amounts the currency can
    /// express. Under UZS that is whole soʻm; the previous version divided raw
    /// minor units and previewed tiyin the server would refuse.
    var perMemberSplitMinor: [Int: Int] {
        guard splitType == .equal, let totalMinor = totalAmountForRequestMinor else { return [:] }
        return DebtCreationSupport.distributeAmount(
            totalMinor,
            across: selectedLenderIds,
            minorStep: minorStep
        )
    }

    /// Whether an equal split of this total lands on identical shares.
    ///
    /// The EQUAL wire shape carries a single `per_member_amount` for everybody
    /// and explicitly *prohibits* `participants.*.planned_amount`
    /// (`app/Http/Requests/Api/Debts/CreateDebtRequest.php:60-74`), so a total
    /// that does not divide into identical legal shares has no EQUAL
    /// representation at all — the differing shares can only travel as CUSTOM
    /// planned amounts.
    var equalSplitHasRemainder: Bool {
        guard splitType == .equal, !selectedLenderIds.isEmpty else { return false }
        guard let totalMinor = totalAmountForRequestMinor else { return false }
        return totalMinor % (selectedLenderIds.count * minorStep) != 0
    }

    /// Stated on the form whenever the chosen Equal split cannot be recorded as
    /// one, so the split type on the finished debt is never a surprise.
    ///
    /// The re-shaping used to happen silently inside `submission()`, and the
    /// created record then reported a split type the creator never picked. It is
    /// now said out loud, right under the per-member range that already shows the
    /// shares differing, *before* the submit rather than after it.
    var equalSplitRemainderNotice: String? {
        // Not `equal_split_divide_evenly` — that string is a submit-time REFUSAL
        // ("total must divide evenly"), and this is a neutral notice on a form that
        // is about to succeed. Borrowing it read as an error the user could not act
        // on. It stays correct where it is actually a failure, in DebtDomainSupport.
        equalSplitHasRemainder ? "equal_split_recorded_as_custom".localized : nil
    }

    /// What each lender ends up owed, shown as a range when the total cannot be
    /// divided to the minor unit.
    var perMemberAmountPreviewText: String? {
        let shares = perMemberSplitMinor.values
        guard let lowest = shares.min(), let highest = shares.max() else { return nil }

        let lowestText = MoneyCodec.currencyString(fromMinorUnits: lowest, code: currencyCode)
        let highestText = MoneyCodec.currencyString(fromMinorUnits: highest, code: currencyCode)
        // A sub-display remainder (UZS hides tiyin) must not render as a range
        // between two identical figures.
        guard lowestText != highestText else { return lowestText }

        return String(format: "amount_range".localized, lowestText, highestText)
    }

    var isFormValid: Bool {
        !normalizedTitle.isEmpty &&
        !selectedMemberIds.isEmpty &&
        totalAmountForRequestMinor != nil
    }

    var filteredCustomAmountsByLenderId: [Int: String] {
        guard splitType == .custom else { return [:] }

        return selectedLenderIds.reduce(into: [:]) { partialResult, lenderId in
            guard let raw = customAmountInputs[lenderId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[lenderId] = cleaned
        }
    }

    mutating func toggleLender(_ lenderId: Int) {
        if selectedMemberIds.contains(lenderId) {
            selectedMemberIds.remove(lenderId)
            customAmountInputs.removeValue(forKey: lenderId)
        } else {
            selectedMemberIds.insert(lenderId)
        }
    }

    /// Names the creditor and drops them from the participant list in one step.
    ///
    /// A creditor who is also a participant is not a debt the server will write:
    /// `validateGroupInput` filters them out of `lenderIds` and refuses the empty
    /// remainder, and the create endpoint answers `debt.creditor_in_participants`.
    /// Clearing the selection here means the picker can never build that request.
    mutating func setCreditor(_ newCreditorId: Int?) {
        creditorId = newCreditorId
        // Re-decided per choice: the caption below the picker states the removal
        // this choice performed, not one an earlier choice performed.
        didExcludeCreditorFromDebtors = false
        pruneResolvedCreditorFromDebtors()
    }

    /// Takes the RESOLVED creditor out of the debtor set, whoever they are.
    ///
    /// The prune used to key off the picker's raw value, so it did nothing for
    /// "Siz / You" — `nil`. An author who had ticked themselves while somebody
    /// else was creditor stayed in `selectedMemberIds` after switching back,
    /// invisible (the name list resolves through the roster the creditor is
    /// already filtered out of) and undroppable. The preview then divided the
    /// total by a head the request would not carry, and every remaining debtor
    /// was signed up for twice the figure the form had shown them.
    ///
    /// Pruning the SET rather than subtracting inside `selectedLenderIds` is
    /// deliberate: `isFormValid`, `totalAmountForRequestMinor`, the custom-amount
    /// rows and the acceptance footnote all read `selectedMemberIds` directly,
    /// so a set that still holds the creditor would keep the CTA enabled over a
    /// submission that builds nothing.
    mutating func pruneResolvedCreditorFromDebtors() {
        guard let resolved = resolvedCreditorId,
              selectedMemberIds.contains(resolved) else {
            return
        }
        selectedMemberIds.remove(resolved)
        customAmountInputs.removeValue(forKey: resolved)
        didExcludeCreditorFromDebtors = true
    }

    func submission(creditorId: Int) -> CreateGroupDebtSubmission? {
        guard let totalMinor = totalAmountForRequestMinor,
              !normalizedTitle.isEmpty,
              !selectedLenderIds.isEmpty else {
            return nil
        }

        // An Equal split whose total does not divide into identical legal shares
        // has no EQUAL representation on the wire: `CreateDebtRequest.php:60-74`
        // sends one `per_member_amount` for everybody and marks
        // `participants.*.planned_amount` as `prohibited` under EQUAL. So the
        // differing shares can only travel as explicit per-lender planned
        // amounts — the CUSTOM shape — and the record will read "Custom Split".
        //
        // That is no longer done behind the creator's back: `equalSplitRemainderNotice`
        // states it on the form, beside the per-member range that already shows
        // the shares differing, so the reshaping is visible before submit. The
        // divisibility test itself is now taken in legal units rather than raw
        // storage minor units, so under UZS (and every other zero-decimal
        // currency) it only fires when whole soʻm genuinely cannot be split
        // evenly — not on every total that is not a multiple of the lender count
        // in tiyin, which was two totals in three.
        let resolvedSplitType: SplitType = equalSplitHasRemainder ? .custom : splitType
        let resolvedCustomAmounts: [Int: String] = equalSplitHasRemainder
            ? perMemberSplitMinor.mapValues { MoneyCodec.decimalString(fromMinorUnits: $0) }
            : filteredCustomAmountsByLenderId

        return CreateGroupDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: totalMinor),
            creditorId: creditorId,
            lenderIds: selectedLenderIds.filter { $0 != creditorId },
            mode: mode,
            splitType: resolvedSplitType,
            customAmountsByLenderId: resolvedCustomAmounts,
            note: normalizedNote,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines),
            witnesses: DebtWitnessDrafting.wireValues(from: witnesses)
        )
    }
}

struct CreateGroupDebtSubmission {
    let title: String
    let amount: String
    /// The user the participants owe. Chosen on the form: the group shape has no
    /// direction field, so the creditor is the whole statement of who is owed.
    let creditorId: Int
    let lenderIds: [Int]
    let mode: DebtMode
    let splitType: SplitType
    let customAmountsByLenderId: [Int: String]
    let note: String
    let currencyCode: String
    let period: String
    let dueDate: String
    /// Empty on every debt created without them. §0.0.21 keeps the array inside
    /// the hashed content, so this is the only chance to carry it.
    let witnesses: [DebtWitness]
}

struct CreatePairDebtDraft {
    var title: String = ""
    var amount: String = ""
    var note: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    /// Matches the server's own default for an omitted `direction`, so an
    /// untouched form can never persist the opposite of what it displays.
    var direction: DebtDirection = .theyOweMe
    /// Independent of `direction` — the settlement rule, not who owes whom.
    /// Defaults to COLLECT_ONLY for the same reason as the group draft:
    /// REPAY_EXACT's reverse leg must be opted into, not inherited.
    var mode: DebtMode = .collectOnly

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amount),
              parsed > 0 else {
            return nil
        }

        return parsed
    }

    var isFormValid: Bool {
        !normalizedTitle.isEmpty && amountMinor != nil
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func submission() -> CreatePairDebtSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty else {
            return nil
        }

        return CreatePairDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            direction: direction,
            mode: mode,
            note: normalizedNote,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreatePairDebtSubmission {
    let title: String
    let amount: String
    let direction: DebtDirection
    let mode: DebtMode
    /// Carried into the acceptance document the counterparty signs — it has a
    /// "Note" line that was blank on every debt this app has ever created,
    /// because no call site passed one.
    let note: String
    let currencyCode: String
    let period: String
    let dueDate: String
}

// MARK: - §3 Duplicate

/// The one date rule of Duplicate: terms are copied, dates never are. A source
/// due date re-derives as the same distance from *today* that it originally had
/// from its own creation day — "give them a week" duplicated on any day is
/// again a week. Without both source dates, or with a nonsensical (negative)
/// distance, the duplicate simply starts with no due date. The free-text
/// "Period" field is NOT a date and is copied verbatim; nothing here schedules
/// anything.
enum DuplicateDatePolicy {
    private static let wireFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func rebasedDueDate(
        sourceDueDate: String?,
        sourceCreatedAt: String?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        guard let due = DateParser.parse(sourceDueDate),
              let created = DateParser.parse(sourceCreatedAt) else {
            return ""
        }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: created),
            to: calendar.startOfDay(for: due)
        ).day ?? 0
        guard days >= 0,
              let rebased = calendar.date(
                  byAdding: .day,
                  value: days,
                  to: calendar.startOfDay(for: now)
              ) else {
            return ""
        }
        return wireFormatter.string(from: rebased)
    }

    /// Amounts always travel into a duplicate as the input-field digit string,
    /// so the form's own normalization can never mangle them. Sources disagree
    /// on shape — debts carry major-unit decimal strings, expenses and history
    /// rows carry integer minor units — and both funnel through here.
    static func amountInput(fromMajorString major: String?) -> String {
        guard let major,
              let minor = MoneyCodec.minorUnits(fromMajorString: major) else {
            return ""
        }
        return MoneyCodec.inputString(fromMinorUnits: minor)
    }

    static func amountInput(fromMinorUnits minor: Int?) -> String {
        guard let minor, minor > 0 else { return "" }
        return MoneyCodec.inputString(fromMinorUnits: minor)
    }
}

/// Duplicate copies the source's WORDS, and a debt whose author the reader has
/// blocked — or whose text the server refused — carries no words to copy: masking
/// runs at DECODE (`Debt.init(from:)`), so `title`, `note` and `period` already
/// hold the redaction placeholder by the time a seeder reads them. Seeding it
/// would submit the redaction back as the creditor's own words: a real, signed
/// debt titled "[Content hidden]", shown to the counterparty and copied verbatim
/// into the acceptance document they sign.
///
/// The same guard the group rename already makes (`GroupDetailView.swift`) —
/// an empty field the user must fill, never a prefilled mask. The sentinel is
/// checked beside the placeholder because a server older than the
/// `content_hidden` stamp puts the literal in the field itself.
private enum DuplicatePrefillText {
    static func unmasked(_ value: String?) -> String {
        guard let value else { return "" }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if BlockedContentMasking.isSentinel(trimmed) { return "" }
        if trimmed == BlockedContentMasking.placeholder
            .trimmingCharacters(in: .whitespacesAndNewlines) {
            return ""
        }
        return value
    }
}

extension CreatePairDebtDraft {
    /// A fresh pair-debt draft carrying the source's TERMS — title, amount,
    /// currency, direction (already viewer-relative on a pair debt), mode, note,
    /// period — with the due date rebased per `DuplicateDatePolicy`. Never
    /// auto-submitted: the duplicate opens the form for review like any draft.
    static func duplicating(_ debt: Debt) -> CreatePairDebtDraft {
        CreatePairDebtDraft(
            // Words the reader cannot see are words they cannot vouch for: a
            // masked title/note/period arrives here as the redaction itself and
            // starts empty rather than being signed back as the creator's own.
            title: DuplicatePrefillText.unmasked(debt.title),
            amount: DuplicateDatePolicy.amountInput(fromMajorString: debt.plannedAmount),
            note: DuplicatePrefillText.unmasked(debt.note),
            currencyCode: debt.currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults(),
            period: DuplicatePrefillText.unmasked(debt.period),
            dueDate: DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: debt.dueDate,
                sourceCreatedAt: debt.createdAt
            ),
            direction: debt.direction ?? .theyOweMe,
            // Never inherited silently by a DEFAULT — but faithfully copied from
            // the source: duplicating a REPAY_EXACT debt means wanting the same
            // settlement rule, and the form shows it before anything is signed.
            mode: debt.mode ?? .collectOnly
        )
    }

    /// The history-row variant. `PairHistoryItem` carries no note and no period,
    /// so those start empty; everything the row does know — title, minor-unit
    /// amount, currency, viewer-relative direction, mode, due date distance —
    /// prefills.
    static func duplicating(_ item: PairHistoryItem) -> CreatePairDebtDraft {
        CreatePairDebtDraft(
            title: DuplicatePrefillText.unmasked(item.title),
            amount: DuplicateDatePolicy.amountInput(fromMinorUnits: item.amount),
            currencyCode: item.currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults(),
            dueDate: DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: item.dueDate,
                sourceCreatedAt: item.eventAt
            ),
            direction: DebtDirection(rawValue: item.direction ?? "") ?? .theyOweMe,
            mode: item.mode ?? .collectOnly
        )
    }
}

extension CreateGroupDebtDraft {
    /// The group twin. Participants and any custom per-member amounts copy by
    /// user id; a member who has since left the group simply fails the picker's
    /// roster match and drops out on screen, visibly. The creditor copies as an
    /// explicit id unless it is the duplicating user (the draft's `nil` = author
    /// convention), and is excluded from the debtor set — the server 422s
    /// `debt.creditor_in_participants` on the overlap, so the draft never opens
    /// with one.
    static func duplicating(_ debt: Debt, currentUserId: Int?) -> CreateGroupDebtDraft {
        let creditorId: Int? = debt.creditorId == currentUserId ? nil : debt.creditorId
        let participantIds = Set(
            (debt.participants ?? [])
                .map(\.userId)
                .filter { $0 != debt.creditorId }
        )
        var customInputs: [Int: String] = [:]
        if debt.splitType == .custom {
            for participant in debt.participants ?? [] where participant.userId != debt.creditorId {
                customInputs[participant.userId] = DuplicateDatePolicy.amountInput(
                    fromMajorString: participant.plannedAmount
                )
            }
        }
        return CreateGroupDebtDraft(
            // Never the moderation mask: see `DuplicatePrefillText`.
            title: DuplicatePrefillText.unmasked(debt.title),
            mode: debt.mode ?? .collectOnly,
            splitType: debt.splitType ?? .equal,
            currencyCode: debt.currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults(),
            totalAmount: DuplicateDatePolicy.amountInput(fromMajorString: debt.plannedAmount),
            note: DuplicatePrefillText.unmasked(debt.note),
            period: DuplicatePrefillText.unmasked(debt.period),
            dueDate: DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: debt.dueDate,
                sourceCreatedAt: debt.createdAt
            ),
            creditorId: creditorId,
            // Carried so the draft can resolve its own creditor from the first
            // frame: a duplicate opens with participants already ticked, and one
            // tap on "Siz" would otherwise leave the duplicating user among the
            // debtors of a debt they are owed.
            authorUserId: currentUserId,
            selectedMemberIds: participantIds,
            customAmountInputs: customInputs
        )
    }
}
