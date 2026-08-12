import Foundation
import SwiftUI

/// The overdue block every debt and expense payload already carries (backend
/// `OverdueBucket::fromDueDate`): `due_date`, `days_overdue`, `bucket`, plus an
/// English `label`. The label is deliberately never rendered — it would hand a
/// ru/uz reader "31-60 days overdue" in English — so the bucket token is mapped
/// to app copy here instead.
///
/// Tone is a deliberate choice, not an oversight. This is money between friends
/// and family, so a three-day-old debt must not look like a collections notice:
/// everything up to three months late stays in the app's ordinary ink, and only
/// the 90+ band reaches for `AppColors.error`, which the palette reserves for
/// genuine trouble.
struct ObligationOverduePresentation: Equatable {
    enum Severity {
        case informational
        case mild
        case firm
        case severe
    }

    let title: String
    /// The exact day count, when there is one worth stating.
    let detail: String?
    let severity: Severity

    var tint: Color {
        switch severity {
        case .informational: return AppColors.textSecondary
        // The palette is monochrome by design (`success`/`warning`/`info` all
        // resolve to `primary`), so "firmer" means the full-strength ink, not a
        // new hue. Red arrives once, at the last band.
        case .mild, .firm: return AppColors.primary
        case .severe: return AppColors.error
        }
    }

    var systemImage: String {
        switch severity {
        case .informational: return "calendar"
        case .mild: return "clock"
        case .firm: return "exclamationmark.circle"
        case .severe: return "exclamationmark.triangle"
        }
    }

    /// Pill and day count are one statement; VoiceOver must not read the number
    /// as an orphaned fragment after it.
    var accessibilityText: String {
        [title, detail].compactMap { $0 }.joined(separator: ", ")
    }

    /// `nil` when there is nothing worth a line: a settled item (the status pill
    /// already reports that), or a bucket this build does not recognise.
    static func make(from metadata: OverdueMetadata?) -> ObligationOverduePresentation? {
        guard let bucket = metadata?.bucket?.trimmingCharacters(in: .whitespacesAndNewlines),
              !bucket.isEmpty else { return nil }

        let days = daysText(metadata?.daysOverdue)

        switch bucket {
        case "current":
            return ObligationOverduePresentation(
                title: "overdue_bucket_current".localized,
                detail: nil,
                severity: .informational
            )

        case "unpaid_no_due_date":
            return ObligationOverduePresentation(
                title: "overdue_bucket_no_due_date".localized,
                detail: nil,
                severity: .informational
            )

        case "1_30":
            return ObligationOverduePresentation(
                title: "overdue_bucket_1_30".localized,
                detail: days,
                severity: .mild
            )

        case "31_60":
            return ObligationOverduePresentation(
                title: "overdue_bucket_31_60".localized,
                detail: days,
                severity: .firm
            )

        case "61_90":
            return ObligationOverduePresentation(
                title: "overdue_bucket_61_90".localized,
                detail: days,
                severity: .firm
            )

        case "90_plus":
            return ObligationOverduePresentation(
                title: "overdue_bucket_90_plus".localized,
                detail: days,
                severity: .severe
            )

        // The backend emits this for anything already settled, and it also
        // guards against a future bucket this build predates: saying nothing
        // beats rendering a raw wire token at the user.
        case "settled":
            return nil

        default:
            return nil
        }
    }

    private static func daysText(_ days: Int?) -> String? {
        guard let days, days > 0 else { return nil }
        return String(format: pluralKey(forDays: days).localized, days)
    }

    /// The bundle carries plain `.strings` and no `.stringsdict`, so the day
    /// count has to pick its own plural form. Russian needs all three; English
    /// collapses few into many; Uzbek has no count agreement at all.
    private static func pluralKey(forDays days: Int) -> String {
        switch LocalizationManager.shared.language {
        case .russian:
            let mod10 = days % 10
            let mod100 = days % 100
            if mod10 == 1 && mod100 != 11 { return "overdue_days_one" }
            if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "overdue_days_few" }
            return "overdue_days_many"

        case .english:
            return days == 1 ? "overdue_days_one" : "overdue_days_many"

        // Uzbek has no count agreement in either script.
        case .uzbek, .uzbekCyrillic:
            return "overdue_days_one"
        }
    }
}

/// One quiet line, shared by the debt and expense detail screens so the same
/// bucket never reads two different ways on two screens.
struct ObligationOverdueBanner: View {
    let presentation: ObligationOverduePresentation

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            AppStatusPill(
                presentation.title,
                systemImage: presentation.systemImage,
                tint: presentation.tint
            )
            // A long localized band ("Просрочено больше трёх месяцев") gets a
            // second line rather than being crushed inside the capsule.
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)

            if let detail = presentation.detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, AppSpacing.xSmall)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.accessibilityText)
    }
}

enum DebtDetailAction: Equatable {
    case finalize
    case accept
    case reject
    case pay
    /// Files a SETTLED debt away (§0.0.12). Not a cancel — the API still has none.
    case close
}

struct DebtDetailNextStep: Equatable {
    let subtitle: String
    let buttonTitle: String
    let action: DebtDetailAction
}

struct DebtDetailProgressSnapshot {
    /// Which leg of the debt these figures describe.
    ///
    /// A REPAY_EXACT debt is two obligations, not one: once the collect leg
    /// settles, `AllocateObligationPaymentCoreAction` opens a reverse
    /// obligation (creditor = participant, debtor = the original recipient),
    /// and both legs come back under the same `source_id` in `debt.obligations`.
    /// Summing them reported a debt of twice its own size, half paid.
    enum Stage {
        /// The original claim: obligations whose creditor is the debt's creditor.
        case collecting
        /// The reverse claim REPAY_EXACT opens after the collect leg settles.
        case returning
    }

    let paidMinorUnits: Int
    let totalMinorUnits: Int
    let progress: Double
    let currencyCode: String
    let stage: Stage

    var paidText: String {
        MoneyCodec.currencyString(fromMinorUnits: paidMinorUnits, code: currencyCode)
    }

    var totalText: String {
        MoneyCodec.currencyString(fromMinorUnits: totalMinorUnits, code: currencyCode)
    }

    var remainingText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: max(totalMinorUnits - paidMinorUnits, 0),
            code: currencyCode
        )
    }

    /// The card must not keep saying "Paid" once the figures switched legs: on a
    /// freshly-settled REPAY_EXACT debt the return leg legitimately reads zero,
    /// and an unchanged "Paid 0" beside a full amount reads as a payment that
    /// vanished.
    var paidLabel: String {
        switch stage {
        case .collecting: return "label_paid".localized
        case .returning: return "debt_progress_returned".localized
        }
    }

    var remainingLabel: String {
        "remaining_label".localized
    }

    /// One sentence explaining why the numbers reset, shown only in the stage
    /// where they do.
    var stageNote: String? {
        switch stage {
        case .collecting: return nil
        case .returning: return "debt_progress_return_stage_note".localized
        }
    }

    static func make(
        from obligations: [ObligationSnapshot]?,
        currencyCode: String,
        debtCreditorId: Int?
    ) -> DebtDetailProgressSnapshot? {
        guard let obligations, !obligations.isEmpty else { return nil }

        // Defensive hygiene rather than a live defect: a debt carries one
        // `currency_code` and every obligation inherits it (the reverse leg is
        // written with the settled leg's code), so a mixed set is not reachable
        // today. Minor units are still only addable within one currency, so a
        // stray row is dropped rather than folded into the sum.
        let sameCurrency = obligations.filter { row in
            guard let code = MoneyCodec.normalizedCurrencyCode(row.currencyCode) else { return true }
            return code == currencyCode
        }
        guard !sameCurrency.isEmpty else { return nil }

        // Partitioning needs an absolute creditor on the debt AND on every row.
        // Without both, the legs cannot be told apart, and silently dropping the
        // rows we cannot classify would hide money — so fall back to the whole
        // set, which is exactly the single-leg case anyway.
        guard let debtCreditorId,
              !sameCurrency.contains(where: { $0.creditorId == nil }) else {
            return snapshot(over: sameCurrency, stage: .collecting, currencyCode: currencyCode)
        }

        let collectLegs = sameCurrency.filter { $0.creditorId == debtCreditorId }
        let repayLegs = sameCurrency.filter { $0.creditorId != debtCreditorId }
        guard !collectLegs.isEmpty else {
            return snapshot(over: sameCurrency, stage: .collecting, currencyCode: currencyCode)
        }

        // The bar stays on the collect legs while any of them is still open —
        // on a multi-participant group debt one participant can already be
        // repaying while another has not paid at all, and switching the
        // denominator then would hide the half that still matters. Only once
        // every collect leg is terminal do the figures move to the return leg,
        // and `stage` makes the card say so.
        let collectStillOpen = collectLegs.contains { $0.status == .open }
        if collectStillOpen || repayLegs.isEmpty {
            return snapshot(over: collectLegs, stage: .collecting, currencyCode: currencyCode)
        }

        return snapshot(over: repayLegs, stage: .returning, currencyCode: currencyCode)
    }

    private static func snapshot(
        over legs: [ObligationSnapshot],
        stage: Stage,
        currencyCode: String
    ) -> DebtDetailProgressSnapshot? {
        guard !legs.isEmpty else { return nil }

        let total = legs.reduce(0) { $0 + $1.amount }
        let paid = legs.reduce(0) { $0 + ($1.amountPaid ?? 0) }
        let progress = total > 0 ? min(Double(paid) / Double(total), 1.0) : 0

        return DebtDetailProgressSnapshot(
            paidMinorUnits: paid,
            totalMinorUnits: total,
            progress: progress,
            currencyCode: currencyCode,
            stage: stage
        )
    }
}

struct DebtDetailParticipantPresentation: Identifiable {
    let id: Int
    let displayName: String
    let plannedAmountText: String?
    /// Where this one person stands on the acceptance the debt is waiting for.
    ///
    /// "Partially accepted" names nobody: without a per-person status the reader
    /// is told the debt is blocked and given no way to tell who is blocking it,
    /// which is the same principle the expense detail screen already states
    /// ("Knowing the expense is 'partially accepted' is useless without knowing
    /// whom to chase", ExpenseDetailView).
    ///
    /// Nil for a wire status this build does not know (handoff §19.1): the row
    /// renders no pill at all rather than a state the server never claimed.
    let statusText: String?
    /// Only the refusal earns colour; pending and accepted are ordinary states,
    /// and the palette reserves `AppColors.error` for genuine trouble.
    let isRejected: Bool

    init(participant: DebtParticipant, currencyCode: String, currentUserId: Int?) {
        id = participant.userId
        // On an "I owe them" pair debt the sole participant IS the reader, so the
        // legal name off the wire listed the user back at themselves as if they
        // were a second, unknown party to their own debt. Everywhere else the app
        // says "you" (ExpenseDetailView, PairChatView, CreateExpenseView), and
        // this screen was the one that talked about the reader in the third
        // person.
        if let currentUserId, participant.userId == currentUserId {
            displayName = "you".localized
        } else {
            displayName =
                participant.fullName?.isEmpty == false
                ? participant.fullName ?? ""
                : "member".localized
        }

        // A planned amount that will not parse is unknown, not zero: the old
        // `?? 0` printed "0 soʻm" beside a real lender's name, which reads as a
        // lender who owes nothing rather than as a figure we could not read.
        plannedAmountText = participant.plannedAmount
            .flatMap(MoneyCodec.minorUnits(fromMajorString:))
            .map { MoneyCodec.currencyString(fromMinorUnits: $0, code: currencyCode) }

        statusText = Self.statusText(for: participant.status)
        isRejected = participant.status == .rejected
    }

    /// The server also sends a `status_label`, but it is English prose
    /// ("Fulfilled") on every locale, so the localized key leads and the wire
    /// label is never rendered — the same rule the overdue bucket follows.
    /// A nil status (a value this build does not know, e.g. handoff §18's
    /// planned DISPUTED) answers nil — no pill, never a guessed state.
    private static func statusText(for status: ParticipantStatus?) -> String? {
        // `FULFILLED` used to sit at `2` and is gone (handoff §0.0.8) — `2` is now
        // ACCEPTED. Its key is retired with it rather than left pointing at a
        // value the server can no longer send.
        status?.title
    }
}

/// An outstanding obligation, not a completed payment. The figure is what is
/// still owed, so it is labelled as remaining and paired with the planned total
/// instead of standing alone under a "Payment" heading that inverts its meaning.
struct DebtDetailObligationPresentation: Identifiable {
    let id: Int
    /// Nil for a status this build does not know (handoff §19.1): the leg
    /// renders no status line rather than one the server never claimed.
    let statusText: String?
    let remainingText: String
    let totalText: String
    /// Which way this particular leg runs, stated for the reader rather than as
    /// an ordinal.
    ///
    /// A REPAY_EXACT debt is two obligations running in opposite directions, and
    /// numbering them "Debt 1" / "Debt 2" made the one place on the screen that
    /// could answer "who owes whom right now" answer with a position in a list.
    /// It is deliberately viewer-relative and not a pair of names: `participants`
    /// carries only the debtor side on both Show endpoints, so the creditor of a
    /// collect leg cannot be named from the payload and "You → " with a blank is
    /// worse than no line. The wording is the screen's own direction vocabulary,
    /// so the row and the headline direction line cannot phrase the same fact two
    /// ways. `nil` when the viewer is a party to neither leg — a group debt is
    /// listed to every member, not only its participants, so a bystander must not
    /// be told they owe anything.
    let partiesText: String?
    /// Whether this viewer may write off what is left of this leg (§0.0.6).
    ///
    /// Creditor only, and only while the obligation is OPEN — the server answers
    /// `403 obligation.only_creditor_allowed` and `409 obligation.not_open`
    /// respectively, so the control is withheld rather than offered into an error.
    /// A cash-loan leg is refused outright (`422 …forgive_not_supported`), but a
    /// cash loan never reaches this screen: its source type is BORROW_REQUEST and
    /// it lives in the pair thread.
    let canForgive: Bool

    init(obligation: ObligationSnapshot, fallbackCurrencyCode: String, currentUserId: Int?) {
        let code = MoneyCodec.normalizedCurrencyCode(obligation.currencyCode) ?? fallbackCurrencyCode
        id = obligation.id
        // Optional chain: an unknown status renders no line, never a guess.
        statusText = obligation.status?.title
        partiesText = Self.partiesText(for: obligation, currentUserId: currentUserId)
        // `.open` only — not "not settled". An unknown status (§19.1) must never
        // unlock a write-off, and neither must CLOSED.
        canForgive = currentUserId != nil
            && (obligation.creditorId ?? obligation.toUserId) == currentUserId
            && obligation.status == .open
            && (obligation.remainingAmount ?? obligation.amount) > 0
        remainingText = MoneyCodec.currencyString(
            fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
            code: code
        )
        totalText = MoneyCodec.currencyString(fromMinorUnits: obligation.amount, code: code)
    }

    /// Consolidated rows key the two parties as `from`/`to` rather than
    /// `debtor`/`creditor`, exactly as `DebtDetailSnapshot.liveDirection` and
    /// `resolveSuggestedPayAmount` already read them, so a row and the direction
    /// line above it cannot disagree about who owes on the same screen.
    private static func partiesText(for obligation: ObligationSnapshot, currentUserId: Int?) -> String? {
        guard let currentUserId else { return nil }
        let debtorId = obligation.debtorId ?? obligation.fromUserId
        let creditorId = obligation.creditorId ?? obligation.toUserId

        if debtorId == currentUserId { return CreateDebtDirectionCopy.optionTitle(for: .iOweThem) }
        if creditorId == currentUserId { return CreateDebtDirectionCopy.optionTitle(for: .theyOweMe) }
        return nil
    }
}

struct DebtDetailSnapshot {
    let title: String
    /// Nil when the wire carried a status this build does not know (handoff
    /// §19.1); the screen renders no status pill rather than a guessed state.
    let status: DebtStatus?
    let statusText: String?
    let amountText: String?
    /// Absent on group debts, which have no direction to report.
    let directionText: String?
    let directionExplanation: String?
    /// Nil for an unknown mode: the facts card drops the mode row rather than
    /// claiming a settlement rule the server never stated.
    let modeText: String?
    let modeExplanation: String?
    let splitTypeText: String?
    let progress: DebtDetailProgressSnapshot?
    let participants: [DebtDetailParticipantPresentation]
    let obligations: [DebtDetailObligationPresentation]
    let nextStep: DebtDetailNextStep?
    let period: String?
    let dueDate: String?
    let overdue: ObligationOverduePresentation?
    let acceptanceDocument: ObligationAcceptanceDocument?
    let suggestedPayAmount: Int?
    /// Whether the creator may still remove this record outright. Not a draft-only
    /// affordance since §0.0.3 — it is the undo window, open until somebody
    /// accepts. See `resolveCanDelete`.
    let canDelete: Bool
    /// Whether the record is still a DRAFT, which is only a matter of what the
    /// delete control is *called*: removing a draft nobody has seen and removing a
    /// finalized record the counterparty is looking at deserve different words.
    let isDraft: Bool
    let informationalMessage: String?
    /// The glyph that goes with `informationalMessage`. A checkmark is right for
    /// "nothing left to pay" and wrong for "waiting to be sent" — the second is a
    /// state the reader is being asked to sit in, not a success.
    let informationalSymbol: String

    static func make(debt: Debt, currentUserId: Int?) -> DebtDetailSnapshot {
        let suggestedPayAmount = resolveSuggestedPayAmount(debt: debt, currentUserId: currentUserId)
        let currencyCode = resolvedCurrencyCode(for: debt)
        let direction = resolveDirection(debt: debt, currentUserId: currentUserId)
        let informational = resolveInformationalNote(
            debt: debt,
            currentUserId: currentUserId,
            suggestedPayAmount: suggestedPayAmount
        )

        // Built once: the direction caption's stage sentence must agree with the
        // stage the progress card is already showing.
        let progressSnapshot = DebtDetailProgressSnapshot.make(
            from: debt.obligations,
            currencyCode: currencyCode,
            debtCreditorId: debt.creditorId
        )

        return DebtDetailSnapshot(
            title: debt.title,
            status: debt.status,
            statusText: debt.status?.title,
            amountText: resolveAmountText(for: debt, currencyCode: currencyCode),
            // Who owes whom is the fact this screen is opened to check, and it
            // is read from `direction` — never inferred from `creatorId`, which
            // on an "I owe them" debt names the debtor.
            directionText: direction.map(CreateDebtDirectionCopy.optionTitle(for:)),
            directionExplanation: direction.map {
                directionExplanation(for: $0, mode: debt.mode, stage: progressSnapshot?.stage)
            },
            modeText: debt.mode?.title,
            // The same plain-language line the create form shows, so the mode
            // is not raw jargon on the screen that reports it back.
            modeExplanation: debt.mode.map { CreateDebtModeCopy.explanation(for: $0) },
            splitTypeText: debt.splitType?.title,
            progress: progressSnapshot,
            participants: (debt.participants ?? []).map {
                DebtDetailParticipantPresentation(
                    participant: $0,
                    currencyCode: currencyCode,
                    currentUserId: currentUserId
                )
            },
            obligations: (debt.obligations ?? []).map {
                DebtDetailObligationPresentation(
                    obligation: $0,
                    fallbackCurrencyCode: currencyCode,
                    currentUserId: currentUserId
                )
            },
            nextStep: resolveNextStep(
                debt: debt,
                currentUserId: currentUserId,
                suggestedPayAmount: suggestedPayAmount
            ),
            period: debt.period,
            // A stored "2026-08-01" reads as machine output in every language;
            // show the same locale-aware date the rest of the app uses.
            dueDate: DateParser.parse(debt.dueDate).map(AppDateFormat.date) ?? debt.dueDate,
            overdue: ObligationOverduePresentation.make(from: debt.overdue),
            acceptanceDocument: resolveAcceptanceDocument(for: debt),
            suggestedPayAmount: suggestedPayAmount,
            canDelete: resolveCanDelete(debt: debt, currentUserId: currentUserId),
            isDraft: debt.status == .draft,
            informationalMessage: informational?.message,
            informationalSymbol: informational?.systemImage ?? "checkmark.circle.fill"
        )
    }

    /// The acceptance document, but only where a decision on it can actually
    /// succeed.
    ///
    /// `ShowDebtAction.php:54-59` builds the document from the actor's
    /// *participant* status alone — PENDING — and `CreateDebtAction.php:138-144`
    /// marks every participant PENDING while `CreateDebtCoreAction.php:65` is
    /// still writing status DRAFT, so a draft debt serves a legally-framed
    /// "I accept this obligation" card to every lender. Pressing it is refused by
    /// `Core/DecideDebtParticipantAction.php:70-76` with 409
    /// `debt.not_finalized`, for the whole draft lifetime, and `debt.created` is
    /// broadcast to the group at draft time so push routes people straight into
    /// it. The same action closes decisions on a settled or cancelled debt
    /// (`:78-84`, 409 `debt.participant_decision_closed`).
    ///
    /// Gating here rather than at one call site covers every entry point that
    /// builds a snapshot. REJECTED is deliberately *not* gated: the server still
    /// accepts a decision there, so hiding the card would strand a participant
    /// who can still act.
    private static func resolveAcceptanceDocument(for debt: Debt) -> ObligationAcceptanceDocument? {
        guard let document = debt.acceptanceDocument else { return nil }

        switch debt.status {
        case .draft, .settled, .closed:
            return nil
        case .active, .partiallyAccepted, .approvalPending, .rejected:
            return document
        case nil:
            // A status this build does not know (handoff §19.1). Whether the
            // server would accept a decision is unknowable here, and a
            // legally-framed "I accept this obligation" card must not be
            // offered under a money state the app cannot name.
            return nil
        }
    }

    /// What the live obligations say, when they say anything at all.
    private enum LiveDirectionReading {
        case known(DebtDirection)
        /// The viewer is the debtor on one open leg and the creditor on another,
        /// against different counterparties — a multi-participant group
        /// REPAY_EXACT mid-life. Either sentence would be half true and hide the
        /// other half, so the screen says nothing rather than picking one.
        case ambiguous
        /// Nothing to read: no obligations on the payload, none still open, or
        /// none the viewer is a party to.
        case unavailable
    }

    /// Who owes whom, read from the live obligations first and only then from
    /// the frozen wire value.
    ///
    /// The server computes `direction` as `forViewer($viewerId, $debt->recipient_id)`
    /// and `recipient_id` never changes, so on a REPAY_EXACT debt it keeps
    /// describing the collect phase forever. Once that leg settles,
    /// `AllocateObligationPaymentCoreAction::maybeCreateRepayObligationForSettledDebtCollection`
    /// opens the reverse obligation and the frozen value — and the `creditorId`
    /// inference below it, which is what group debts actually fall through to —
    /// become the exact opposite of the truth, on the same screen whose CTA is
    /// "Record Repayment". The obligations carry absolute `creditor_id`/`debtor_id`,
    /// so they are the honest source whenever the payload includes them.
    ///
    /// `direction` still wins when there are no obligations to read: it already
    /// arrives viewer-relative and is authoritative for list-sourced and
    /// pre-finalize rows. Group debts never carry it, so the direction has to be
    /// inferred — and there the viewer may be neither party: a group debt is
    /// listed to every member, not only its participants, so anyone can open one
    /// they have nothing to do with. Not-the-creditor therefore does NOT mean
    /// debtor. Only a viewer who is actually on the debtor side gets `.iOweThem`;
    /// a bystander gets nil and the screen stays silent rather than telling them
    /// they owe money.
    private static func resolveDirection(debt: Debt, currentUserId: Int?) -> DebtDirection? {
        switch liveDirection(debt: debt, currentUserId: currentUserId) {
        case .known(let direction):
            return direction
        case .ambiguous:
            return nil
        case .unavailable:
            break
        }

        if let direction = debt.direction { return direction }
        guard let currentUserId, let creditorId = debt.creditorId, creditorId > 0 else { return nil }
        if creditorId == currentUserId { return .theyOweMe }

        let isParticipant = debt.participants?.contains { $0.userId == currentUserId } ?? false
        let owesAnObligation = debt.obligations?.contains { $0.debtorId == currentUserId } ?? false
        return (isParticipant || owesAnObligation) ? .iOweThem : nil
    }

    private static func liveDirection(debt: Debt, currentUserId: Int?) -> LiveDirectionReading {
        guard let currentUserId, let obligations = debt.obligations else { return .unavailable }

        let openLegs = obligations.filter { $0.status == .open }
        guard !openLegs.isEmpty else { return .unavailable }

        // Consolidated rows key the two parties as `from`/`to` rather than
        // `debtor`/`creditor`; `resolveSuggestedPayAmount` already treats
        // `fromUserId` as the payer, and the two must not disagree about who
        // owes on the same screen.
        let owingLegs = openLegs.filter { $0.debtorId == currentUserId || ($0.debtorId == nil && $0.fromUserId == currentUserId) }
        let owedLegs = openLegs.filter { $0.creditorId == currentUserId || ($0.creditorId == nil && $0.toUserId == currentUserId) }

        if !owingLegs.isEmpty && !owedLegs.isEmpty {
            // Two open legs with a single counterparty still have one honest
            // answer: the leg the viewer has to act on. With more than one
            // counterparty the legs are unrelated halves of a group debt and no
            // single sentence is true of both.
            let counterparties = Set(
                (owingLegs.compactMap { $0.creditorId ?? $0.toUserId }
                    + owedLegs.compactMap { $0.debtorId ?? $0.fromUserId })
                    .filter { $0 != currentUserId }
            )
            return counterparties.count > 1 ? .ambiguous : .known(.iOweThem)
        }

        if !owingLegs.isEmpty { return .known(.iOweThem) }
        if !owedLegs.isEmpty { return .known(.theyOweMe) }
        return .unavailable
    }

    /// The plain-language caption under the direction line.
    ///
    /// REPAY_EXACT reverses: the caption is only ever true of the current stage,
    /// so the stage sentence is appended to it rather than replacing it. It is
    /// deliberately not appended on COLLECT_ONLY, where nothing comes back.
    private static func directionExplanation(
        for direction: DebtDirection,
        // Optional because the wire mode is (handoff §19.1): an unknown mode
        // keeps the base sentence and claims nothing about a return leg.
        mode: DebtMode?,
        stage: DebtDetailProgressSnapshot.Stage?
    ) -> String {
        let base = CreateDebtDirectionCopy.explanation(for: direction)
        guard mode == .repayExact else { return base }
        // "Once this is collected, the same amount comes back the other way" is a
        // promise about a leg that has already opened once the card above reads
        // "Returned" — two claims about the same debt, one of them stale. The
        // sentence is only true while the collect leg is still running.
        guard stage != .returning else { return base }
        return base + " " + "debt_dir_repay_exact_stage_note".localized
    }

    /// The headline figure, or `nil` when nothing on the wire carries one.
    ///
    /// The fallback used to be `debt.target_amount`, a key no live debt endpoint
    /// emits: `ShowDebtAction.php:90-120`, `ListGroupDebtsAction.php:45-66` and
    /// `ListPairDebtsAction.php:40-75` all send `finalized_amount` and nothing
    /// else, and `finalized_amount` is null until finalize
    /// (`CreateDebtCoreAction.php:66`). `target_amount` exists only on obligation
    /// consolidation proposals, an unrelated resource. So every DRAFT debt opened
    /// its detail screen with a title, a status pill and no amount at all.
    ///
    /// Show *does* send `participants[].planned_amount`
    /// (`ShowDebtAction.php:112-118`, and the pair equivalent at
    /// `ShowPairDebtController.php:98-102`), and their sum is exactly the debt's
    /// planned total, so that is the honest fallback. It stays optional on
    /// purpose: neither list endpoint sends participants, so a list-sourced debt
    /// genuinely has no figure, and a fabricated "0" would read as a debt of
    /// nothing rather than as an unknown.
    private static func resolveAmountText(for debt: Debt, currencyCode: String) -> String? {
        if let finalizedAmount = debt.finalizedAmount {
            if let amountMinor = MoneyCodec.minorUnits(fromMajorString: finalizedAmount) {
                return MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode)
            }
            return "\(finalizedAmount) \(currencyCode)"
        }

        guard let plannedTotal = plannedTotalMinor(for: debt) else { return nil }
        return MoneyCodec.currencyString(fromMinorUnits: plannedTotal, code: currencyCode)
    }

    /// The debt's planned total in storage minor units, or `nil` when nothing in
    /// the payload states one — never `0`, which renders as a real debt of
    /// nothing.
    ///
    /// `planned_amount` is now on every debt payload (§0.0.9) and is the answer
    /// wherever it arrives, including on list rows, which never carried
    /// participant shares. Summing the participants stays as the fallback for a
    /// deployment older than that key; it is the same figure by construction —
    /// the server computes `planned_amount` as the sum of those shares.
    static func plannedTotalMinor(for debt: Debt) -> Int? {
        if let stated = debt.plannedAmount.flatMap(MoneyCodec.minorUnits(fromMajorString:)) {
            return stated
        }
        let shares = (debt.participants ?? [])
            .compactMap { $0.plannedAmount.flatMap(MoneyCodec.minorUnits(fromMajorString:)) }
        guard !shares.isEmpty else { return nil }
        return shares.reduce(0, +)
    }

    private static func resolvedCurrencyCode(for debt: Debt) -> String {
        MoneyCodec.normalizedCurrencyCode(debt.currencyCode)
            ?? debt.obligations?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) }.first
            ?? "UZS"
    }

    private static func resolveNextStep(
        debt: Debt,
        currentUserId: Int?,
        suggestedPayAmount: Int?
    ) -> DebtDetailNextStep? {
        switch debt.status {
        case .draft:
            guard debt.creatorId == currentUserId else { return nil }
            return DebtDetailNextStep(
                subtitle: "finalize_debt_desc".localized,
                buttonTitle: "finalize_debt".localized,
                action: .finalize
            )

        case .active, .partiallyAccepted:
            // Through the same gate the card uses, so the pinned bar and the
            // scrolled card can never disagree about whether there is a
            // document to act on.
            if resolveAcceptanceDocument(for: debt) != nil {
                return DebtDetailNextStep(
                    subtitle: "debt_review_terms_desc".localized,
                    buttonTitle: "button_accept_terms".localized,
                    action: .accept
                )
            }
            guard suggestedPayAmount != nil else { return nil }
            return DebtDetailNextStep(
                subtitle: "record_repayment_desc".localized,
                buttonTitle: "record_repayment".localized,
                action: .pay
            )

        case .approvalPending:
            return nil

        case .settled:
            // Filing a settled debt away (§0.0.12), the exact counterpart of the
            // expense close this screen's twin has always offered. Creator only,
            // matching the server. It moves no money.
            guard debt.creatorId == currentUserId else { return nil }
            return DebtDetailNextStep(
                subtitle: "debt_close_desc".localized,
                buttonTitle: "debt_close".localized,
                action: .close
            )

        // A rejection is no longer terminal (§0.0.4) — but the reversal needs no
        // entry here. `resolveAcceptanceDocument` already lets `.rejected`
        // through, and both readers of `nextStep` (the pinned bar and the
        // in-scroll subtitle) stand down whenever a document resolved, because
        // the acceptance card carries its own Accept. Adding an arm would put a
        // second Accept on the same screen.
        case .closed, .rejected:
            return nil

        case nil:
            // Unknown status (handoff §19.1): no next-step CTA. Offering
            // finalize or pay under a state the app cannot name would act on
            // a guess about money.
            return nil
        }
    }

    private static func resolveSuggestedPayAmount(
        debt: Debt,
        currentUserId: Int?
    ) -> Int? {
        guard let currentUserId else { return nil }
        guard let obligations = debt.obligations, !obligations.isEmpty else { return nil }

        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.debtorId == currentUserId || obligation.fromUserId == currentUserId else {
                return partial
            }
            return partial + (obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0))
        }

        return remaining > 0 ? remaining : nil
    }

    /// `DELETE /{scope}/debts/{debt}` is gated on the money truth alone since
    /// §0.0.3: **whether an obligation exists**, not whether the record is still a
    /// draft. So the creator now gets a real undo window — a draft, a finalized
    /// record nobody has decided, and one the counterparty *rejected* are all
    /// removable, because a rejection creates nothing and nobody owes anything.
    /// The moment somebody accepts, an obligation exists and the answer is
    /// `409 debt.delete_has_obligations`. `debt.not_draft` is no longer emitted.
    ///
    /// Two client-side guards mirror that, and the second is the important one:
    ///
    /// - 403 `debt.only_creator_allowed` — anyone but the creator.
    /// - An obligation exists, **or any participant has ACCEPTED**. The
    ///   participant test is the primary one. `obligations` is absent from list
    ///   and seed payloads rather than empty, so `?? []` reads "not loaded" as
    ///   "nothing owed" — harmless while a `.draft` guard stood in front of it,
    ///   and an offer of a delete that must 409 without one.
    private static func resolveCanDelete(
        debt: Debt,
        currentUserId: Int?
    ) -> Bool {
        guard let currentUserId else { return false }
        guard debt.creatorId == currentUserId else { return false }
        guard (debt.obligations ?? []).isEmpty else { return false }
        // ACCEPTED is what creates the obligation, so it is the honest predicate
        // on a payload whose `obligations` may simply not have been fetched.
        return !(debt.participants ?? []).contains { $0.status == .accepted }
    }

    /// The quiet line a screen with no action to offer still owes the reader.
    struct InformationalNote: Equatable {
        let message: String
        let systemImage: String
    }

    private static func resolveInformationalNote(
        debt: Debt,
        currentUserId: Int?,
        suggestedPayAmount: Int?
    ) -> InformationalNote? {
        // A draft debt is a dead end for everyone but its creator: the lenders'
        // Accept/Reject is refused with 409 `debt.not_finalized`
        // (`Core/DecideDebtParticipantAction.php:70-76`), which is why the acceptance
        // card is now gated off above, and `resolveNextStep` offers Finalize only
        // to the creator. Without this line a lender opening a draft — often
        // straight from the `debt.created` push, which fires at draft time — got
        // a title, a status pill and nothing that said what to do or wait for.
        // The creator needs no line: the pinned Finalize bar is the answer.
        if debt.status == .draft {
            guard debt.creatorId != currentUserId else { return nil }
            return InformationalNote(
                message: "meta_waiting_finalize".localized,
                systemImage: "clock"
            )
        }

        if debt.status == .active && suggestedPayAmount == nil {
            return InformationalNote(
                message: "no_open_obligations_debt".localized,
                systemImage: "checkmark.circle.fill"
            )
        }

        // A REJECTED debt with a live acceptance document is not inactive — it is
        // waiting on a reversal this reader can still make (§0.0.4). Saying "this
        // debt is inactive" under a green checkmark, directly above an Accept
        // button, would contradict the control beside it.
        if debt.status == .rejected, resolveAcceptanceDocument(for: debt) != nil {
            return InformationalNote(
                message: "debt_rejected_can_accept".localized,
                systemImage: "arrow.uturn.backward"
            )
        }

        if debt.status == .settled || debt.status == .closed || debt.status == .rejected {
            // §0.0.22: a mutually voided debt lands on `status: 4` CLOSED — the
            // same status a settled-and-filed debt reaches — so the status alone
            // cannot tell "we both agreed to cancel this" from "this was paid".
            // The confirmed void request is the only thing on the payload that
            // can, and without it the reader is told a cancelled money claim was
            // satisfied.
            if debt.voidRequest?.status == .confirmed {
                return InformationalNote(
                    message: "debt_inactive_voided".localized,
                    systemImage: "arrow.uturn.backward.circle"
                )
            }
            return InformationalNote(
                message: "debt_inactive".localized,
                systemImage: "checkmark.circle.fill"
            )
        }

        return nil
    }
}


// MARK: - Phase-2 route availability (retired)

/// Erases the persisted "this route is missing" verdicts an earlier build wrote.
///
/// Until build 51 a 404 from `/debts/{id}/remind` or the three `void-*` routes
/// latched the whole feature off for seven days ACROSS LAUNCHES, keyed per API
/// host. That was a workaround for a deploy on which those routes existed on no
/// branch, and §0.0.22 has revoked its premise twice over: all four routes are
/// live (probed on dev and prod 2026-08-13 — every one answers 401, not 404),
/// and the refusals moved off 404 entirely. A non-party now gets 403; a
/// non-creditor asking to remind gets 403 `obligation.only_creditor_allowed`; a
/// wrong-state debt gets 409 `debt.invalid_state`. A 404 from these routes can
/// therefore only mean the DEBT is gone, which is a fact about one record and
/// must never take the feature down app-wide.
///
/// The verdict was also self-sealing: the only thing that cleared it was a
/// successful call, and while it held the button was hidden, so nothing could
/// tap. An install that latched before the deploy would have stayed dark for a
/// week after the routes went live. The stored stamps survive the app update, so
/// the removal has to reach back and delete them rather than merely stop writing
/// new ones.
enum DebtRouteAvailabilityCleanup {
    private static let keyPrefix = "debt.route_missing_since."
    private static let doneKey = "debt.route_missing_since.purged"

    /// Idempotent and cheap; called from both centers' inits so it runs on the
    /// first debt screen of the first launch of this build, whichever center the
    /// user reaches first.
    static func purgeLegacyVerdicts(storage: UserDefaults = .standard) {
        guard !storage.bool(forKey: doneKey) else { return }
        for key in storage.dictionaryRepresentation().keys where key.hasPrefix(keyPrefix) {
            storage.removeObject(forKey: key)
        }
        storage.set(true, forKey: doneKey)
    }
}


// MARK: - §6 "Eslatish" (Remind)

/// The creditor's nudge (backend §5.2): `POST /debts/{debt}/remind`, throttled
/// server-side at one per debt per 24 hours.
///
/// App-wide rather than per-screen so the cooldown survives navigation: a 429's
/// `retry_after` is remembered per debt and rendered as a plain sentence
/// ("possible again tomorrow"), never as an error — the throttle IS the
/// feature working. Every other refusal is a sentence about THIS debt; nothing
/// here takes the feature down, because §0.0.22 leaves the route no "does not
/// exist" answer to give.
@MainActor
final class DebtRemindCenter: ObservableObject {
    static let shared = DebtRemindCenter()

    enum Outcome {
        case sent
        case coolingDown(until: Date)
        case failed(message: String)
    }

    @Published private(set) var retryAtByDebtId: [Int: Date] = [:]
    @Published private(set) var inFlightDebtId: Int?

    private let apiClient: APIClient
    /// The server's own cadence when a 429 arrives without a window.
    private static let fallbackCooldown: TimeInterval = 24 * 60 * 60

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
        DebtRouteAvailabilityCleanup.purgeLegacyVerdicts()
    }

    func cooldownEnd(debtId: Int, now: Date = Date()) -> Date? {
        guard let until = retryAtByDebtId[debtId], until > now else { return nil }
        return until
    }

    func remind(debtId: Int) async -> Outcome {
        guard inFlightDebtId == nil else {
            return .failed(message: ErrorMessageResolver.fallbackMessage)
        }
        inFlightDebtId = debtId
        defer { inFlightDebtId = nil }

        do {
            try await apiClient.requestVoid(.remindDebt(debtId: debtId), method: "POST")
            // Sent: the server's own throttle now holds for 24h; mirror it so
            // the button tells the truth without a second round trip.
            let until = Date().addingTimeInterval(Self.fallbackCooldown)
            retryAtByDebtId[debtId] = until
            return .sent
        } catch {
            guard case APIError.serverError(let payload) = error else {
                return .failed(message: ErrorMessageResolver.visibleMessage(for: error)
                    ?? ErrorMessageResolver.fallbackMessage)
            }
            if payload.code == "reminder.too_soon" || payload.status == 429 {
                // A zero window is treated as no window at all. §0.0.22 fixed a
                // `retry_after` that always read 0; an install that meets an
                // older deploy would otherwise set `until` to right now, and
                // `cooldownEnd` (which requires `until > now`) would report no
                // cooldown at all — the one state a 429 rules out.
                let window = payload.retryAfter.map(TimeInterval.init).flatMap { $0 > 0 ? $0 : nil }
                let until = Date().addingTimeInterval(window ?? Self.fallbackCooldown)
                retryAtByDebtId[debtId] = until
                return .coolingDown(until: until)
            }
            // §0.0.22 gave remind two refusals whose shared-table sentences were
            // written for other actions, so they are re-worded HERE and the
            // table entries left alone for the callers they were written for:
            // `obligation.only_creditor_allowed` reads "…can write this off"
            // (§0.0.6 Forgive) and `debt.invalid_state` is folded in with
            // `error_code_already_finalized`, which is wrong for a draft or an
            // already-settled debt. Both are race-window answers — the button is
            // creditor-and-status gated — but a race deserves a true sentence.
            if payload.code == "obligation.only_creditor_allowed" {
                return .failed(message: "error_code_remind_only_creditor".localized)
            }
            if payload.code == "debt.invalid_state" {
                return .failed(message: "error_code_remind_invalid_state".localized)
            }
            // A 404 no longer means "this server has no such route" (§0.0.22
            // moved every not-allowed case to 403/409), so it can only mean the
            // debt itself is gone — and production's `code: resource_not_found`
            // resolves to exactly that sentence rather than being swallowed.
            return .failed(message: ErrorMessageResolver.visibleMessage(for: error)
                ?? ErrorMessageResolver.fallbackMessage)
        }
    }

    func reset() {
        retryAtByDebtId = [:]
        inFlightDebtId = nil
    }
}


// MARK: - §11.1 Void / correct

/// The two-sided cancel's client half (backend §9.1). One party asks; the
/// counterparty confirms or declines; a live obligation never mutates in place.
/// Every refusal is a sentence about ONE debt, rendered inline where the action
/// was tapped: §0.0.22 leaves these three routes no "does not exist" answer, so
/// nothing they return can be read as the feature being absent.
@MainActor
final class DebtVoidCenter: ObservableObject {
    static let shared = DebtVoidCenter()

    enum Outcome {
        case succeeded
        case failed
    }

    @Published private(set) var inFlightDebtId: Int?
    /// Keyed by debt, because this object is app-wide and its state outlives the
    /// screen that produced it. One shared string meant debt #1's refusal
    /// ("a cancellation is already requested") rendered inside debt #2's card,
    /// under buttons that were in fact available — a false statement about the
    /// obligation the reader is actually looking at.
    @Published private(set) var errorByDebtId: [Int: String] = [:]
    /// Debts this device asked to void as part of a CORRECTION — the replacement
    /// record was created on the spot, off the void REQUEST rather than off the
    /// counterparty's agreement.
    ///
    /// Remembered across launches because the decline can arrive days later: a
    /// refused void leaves the original and its replacement both live, both
    /// signed and both counted into every balance, and neither screen otherwise
    /// says the two are related. Sign-out drops the list — it is one user's
    /// record of what they did.
    @Published private(set) var correctedDebtIds: [Int]

    private let apiClient: APIClient
    /// Enough to cover any plausible run of open corrections without the list
    /// growing for the life of the install.
    private static let correctionMemoryLimit = 50
    private static let correctionMemoryKey = "debt.corrections_awaiting_void"

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
        DebtRouteAvailabilityCleanup.purgeLegacyVerdicts()
        self.correctedDebtIds = UserDefaults.standard
            .array(forKey: Self.correctionMemoryKey) as? [Int] ?? []
    }

    func errorMessage(debtId: Int) -> String? {
        errorByDebtId[debtId]
    }

    /// Whether a replacement for this debt is already out there, waiting on a
    /// void the counterparty has not agreed to.
    func hasCorrectionAwaitingVoid(debtId: Int) -> Bool {
        correctedDebtIds.contains(debtId)
    }

    func recordCorrection(debtId: Int) {
        guard !correctedDebtIds.contains(debtId) else { return }
        correctedDebtIds.append(debtId)
        if correctedDebtIds.count > Self.correctionMemoryLimit {
            correctedDebtIds.removeFirst(correctedDebtIds.count - Self.correctionMemoryLimit)
        }
        persistCorrections()
    }

    /// The void went through, so the replacement is the only live record and
    /// there is nothing left to reconcile.
    func clearCorrection(debtId: Int) {
        guard correctedDebtIds.contains(debtId) else { return }
        correctedDebtIds.removeAll { $0 == debtId }
        persistCorrections()
    }

    private func persistCorrections() {
        UserDefaults.standard.set(correctedDebtIds, forKey: Self.correctionMemoryKey)
    }

    /// Called when the screen reloads: a refusal describes a state the fresh
    /// payload has just replaced, so it must not outlive it.
    func clearError(debtId: Int) {
        errorByDebtId.removeValue(forKey: debtId)
    }

    func requestVoid(debtId: Int) async -> Outcome {
        await perform(debtId: debtId, endpoint: .voidRequestDebt(debtId: debtId))
    }

    func confirmVoid(debtId: Int) async -> Outcome {
        await perform(debtId: debtId, endpoint: .voidConfirmDebt(debtId: debtId))
    }

    func declineVoid(debtId: Int) async -> Outcome {
        await perform(debtId: debtId, endpoint: .voidDeclineDebt(debtId: debtId))
    }

    func reset() {
        inFlightDebtId = nil
        errorByDebtId = [:]
        // Debt ids are the SERVER's numbering: whoever signs in next must not
        // inherit the previous account's corrections.
        correctedDebtIds = []
        persistCorrections()
    }

    private func perform(debtId: Int, endpoint: APIEndpoints.Path) async -> Outcome {
        guard inFlightDebtId == nil else { return .failed }
        inFlightDebtId = debtId
        errorByDebtId.removeValue(forKey: debtId)
        defer { inFlightDebtId = nil }

        do {
            try await apiClient.requestVoid(endpoint, method: "POST")
            return .succeeded
        } catch {
            // Every status resolves the same way now. 409 debt.void_already_requested,
            // 409 debt.not_voidable and §0.0.22's 409 debt.obligations_locked_by_payments
            // (mapped to `error_code_obligations_locked_by_payments`) reach their own
            // sentences through the standard mapping; 403 covers the non-party; and a
            // 404, which under §0.0.22 can only mean this debt is gone, arrives with
            // production's `code: resource_not_found` and resolves to "This item is no
            // longer available" (Core/ErrorMessageResolver.swift:474-489) — which used
            // to be the reason the 404 was intercepted, and is now simply true.
            errorByDebtId[debtId] = ErrorMessageResolver.visibleMessage(for: error)
                ?? ErrorMessageResolver.fallbackMessage
            return .failed
        }
    }
}
