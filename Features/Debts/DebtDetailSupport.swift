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

        case .uzbek:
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
}

struct DebtDetailNextStep: Equatable {
    let subtitle: String
    let buttonTitle: String
    let action: DebtDetailAction
}

struct DebtDetailProgressSnapshot {
    let paidMinorUnits: Int
    let totalMinorUnits: Int
    let progress: Double
    let currencyCode: String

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

    static func make(
        from obligations: [ObligationSnapshot]?,
        currencyCode: String
    ) -> DebtDetailProgressSnapshot? {
        guard let obligations, !obligations.isEmpty else { return nil }

        let total = obligations.reduce(0) { $0 + $1.amount }
        let paid = obligations.reduce(0) { $0 + ($1.amountPaid ?? 0) }
        let progress = total > 0 ? min(Double(paid) / Double(total), 1.0) : 0

        return DebtDetailProgressSnapshot(
            paidMinorUnits: paid,
            totalMinorUnits: total,
            progress: progress,
            currencyCode: currencyCode
        )
    }
}

struct DebtDetailParticipantPresentation: Identifiable {
    let id: Int
    let displayName: String
    let plannedAmountText: String?

    init(participant: DebtParticipant, currencyCode: String) {
        id = participant.userId
        displayName =
            participant.fullName?.isEmpty == false
            ? participant.fullName ?? ""
            : "member".localized

        // A planned amount that will not parse is unknown, not zero: the old
        // `?? 0` printed "0 soʻm" beside a real lender's name, which reads as a
        // lender who owes nothing rather than as a figure we could not read.
        plannedAmountText = participant.plannedAmount
            .flatMap(MoneyCodec.minorUnits(fromMajorString:))
            .map { MoneyCodec.currencyString(fromMinorUnits: $0, code: currencyCode) }
    }
}

/// An outstanding obligation, not a completed payment. The figure is what is
/// still owed, so it is labelled as remaining and paired with the planned total
/// instead of standing alone under a "Payment" heading that inverts its meaning.
struct DebtDetailObligationPresentation: Identifiable {
    let id: Int
    let statusText: String
    let remainingText: String
    let totalText: String

    init(obligation: ObligationSnapshot, fallbackCurrencyCode: String) {
        let code = MoneyCodec.normalizedCurrencyCode(obligation.currencyCode) ?? fallbackCurrencyCode
        id = obligation.id
        statusText = obligation.status.title
        remainingText = MoneyCodec.currencyString(
            fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
            code: code
        )
        totalText = MoneyCodec.currencyString(fromMinorUnits: obligation.amount, code: code)
    }
}

struct DebtDetailSnapshot {
    let title: String
    let status: DebtStatus
    let statusText: String
    let amountText: String?
    /// Absent on group debts, which have no direction to report.
    let directionText: String?
    let directionExplanation: String?
    let modeText: String
    let modeExplanation: String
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
    /// DELETE is the only removal the backend offers, and it is a draft delete —
    /// never a reversal of a live debt. See `resolveCanDeleteDraft`.
    let canDeleteDraft: Bool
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

        return DebtDetailSnapshot(
            title: debt.title,
            status: debt.status,
            statusText: debt.status.title,
            amountText: resolveAmountText(for: debt, currencyCode: currencyCode),
            // Who owes whom is the fact this screen is opened to check, and it
            // is read from `direction` — never inferred from `creatorId`, which
            // on an "I owe them" debt names the debtor.
            directionText: direction.map(CreateDebtDirectionCopy.optionTitle(for:)),
            directionExplanation: direction.map(CreateDebtDirectionCopy.explanation(for:)),
            modeText: debt.mode.title,
            // The same plain-language line the create form shows, so the mode
            // is not raw jargon on the screen that reports it back.
            modeExplanation: CreateDebtModeCopy.explanation(for: debt.mode),
            splitTypeText: debt.splitType?.title,
            progress: DebtDetailProgressSnapshot.make(
                from: debt.obligations,
                currencyCode: currencyCode
            ),
            participants: (debt.participants ?? []).map {
                DebtDetailParticipantPresentation(participant: $0, currencyCode: currencyCode)
            },
            obligations: (debt.obligations ?? []).map {
                DebtDetailObligationPresentation(obligation: $0, fallbackCurrencyCode: currencyCode)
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
            canDeleteDraft: resolveCanDeleteDraft(debt: debt, currentUserId: currentUserId),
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
        case .draft, .settled, .cancelled:
            return nil
        case .active, .partiallyAccepted, .approvalPending, .rejected:
            return document
        }
    }

    /// `direction` already arrives viewer-relative, so it is authoritative when
    /// present. Group debts never carry it, so the direction has to be inferred —
    /// and there the viewer may be neither party: a group debt is listed to every
    /// member, not only its participants, so anyone can open one they have nothing
    /// to do with. Not-the-creditor therefore does NOT mean debtor. Only a viewer
    /// who is actually on the debtor side gets `.iOweThem`; a bystander gets nil
    /// and the screen stays silent rather than telling them they owe money.
    private static func resolveDirection(debt: Debt, currentUserId: Int?) -> DebtDirection? {
        if let direction = debt.direction { return direction }
        guard let currentUserId, let creditorId = debt.creditorId, creditorId > 0 else { return nil }
        if creditorId == currentUserId { return .theyOweMe }

        let isParticipant = debt.participants?.contains { $0.userId == currentUserId } ?? false
        let owesAnObligation = debt.obligations?.contains { $0.debtorId == currentUserId } ?? false
        return (isParticipant || owesAnObligation) ? .iOweThem : nil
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

    /// Sum of the participants' `planned_amount` in storage minor units, or `nil`
    /// when the payload carries no participant with a readable amount — never
    /// `0`, which renders as a real debt of nothing.
    static func plannedTotalMinor(for debt: Debt) -> Int? {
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

        case .settled, .cancelled, .rejected:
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

    /// There is no cancel or void of a live debt anywhere in the API. The only
    /// removal route is `DELETE /{scope}/debts/{debt}`, and `DeleteDebtCoreAction`
    /// rejects everything else: 403 `debt.only_creator_allowed` for anyone but
    /// the creator, 409 `debt.not_draft` once it is finalized, and 409
    /// `debt.delete_has_obligations` if obligations already exist. Mirror all
    /// three here so the control is never offered where the call must fail.
    private static func resolveCanDeleteDraft(
        debt: Debt,
        currentUserId: Int?
    ) -> Bool {
        guard debt.status == .draft else { return false }
        guard let currentUserId else { return false }
        guard debt.creatorId == currentUserId else { return false }
        return (debt.obligations ?? []).isEmpty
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

        if debt.status == .settled || debt.status == .cancelled || debt.status == .rejected {
            return InformationalNote(
                message: "debt_inactive".localized,
                systemImage: "checkmark.circle.fill"
            )
        }

        return nil
    }
}
