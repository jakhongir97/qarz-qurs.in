import SwiftUI

struct CreateDebtFormSection: View {
    @Binding var draft: CreateGroupDebtDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    var lenderNamesById: [Int: String] = [:]
    /// Everyone the creditor picker may offer, including the form's author.
    var creditorCandidates: [GroupMember] = []
    var currentUserId: Int? = nil
    /// The chosen creditor's name, or `nil` when it is the author — which is what
    /// keeps the direction sentence saying "…will owe you" on the common path.
    var creditorDisplayName: String? = nil
    /// Wire field names the server's content filter refused on the last submit.
    /// A 422 for `moderation.objectionable_content` arrives only inside
    /// `errors.<field>[0]`, so a form carrying a title, a period and a note can
    /// only say which of the three was rejected by keying off the field map.
    var refusedContentFields: Set<String> = []
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    let onSelectLenders: () -> Void
    @State private var showsOptions = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedLenderNames: [String] {
        draft.selectedMemberIds.sorted().compactMap { lenderNamesById[$0] }
    }

    /// Creating a debt against the wrong person is the worst error this screen
    /// can produce, so the names stay visible instead of collapsing to a count.
    private var lendersSummaryText: String {
        let names = selectedLenderNames
        guard !names.isEmpty else { return "select_lenders".localized }
        guard names.count > 2 else { return names.joined(separator: ", ") }
        return String(
            format: "names_plus_more".localized,
            names.prefix(2).joined(separator: ", "),
            names.count - 2
        )
    }

    // The single most important fact of a debt — who will owe whom — must be
    // stated in words before submit, not implied by a picker count. A group debt
    // takes `creditor_id` and no direction, so the creditor picker above is the
    // whole statement of who is owed and this sentence follows it. It used to
    // follow `mode`, which promised the opposite half the time, and then was
    // frozen at "…will owe you" while the form hardcoded its author as creditor.
    private var directionText: String? {
        guard !selectedLenderNames.isEmpty else { return nil }
        // `debt_direction_lend` was authored for the pair form, where the
        // substitution is exactly one person, and Russian agrees the verb with
        // its subject: "Aziza будет вам должен(-на)" is right for one name and
        // wrong for a list. The app ships no .stringsdict, so one string cannot
        // serve both arities and the plural gets its own key.
        let isPlural = selectedLenderNames.count > 1
        let base: String
        if let creditorDisplayName {
            let key = isPlural ? "debt_direction_lend_many_to" : "debt_direction_lend_to"
            base = String(format: key.localized, lendersSummaryText, creditorDisplayName)
        } else {
            let key = isPlural ? "debt_direction_lend_many" : "debt_direction_lend"
            base = String(format: key.localized, lendersSummaryText)
        }
        // REPAY_EXACT makes the net contract zero: the selected people pay the
        // creditor, and then the creditor returns the same amount. Stating only
        // the first leg described the opposite of what the debt does. Composed
        // exactly as DebtDetailSupport.swift:650 does on the detail screen.
        guard draft.mode == .repayExact else { return base }
        return base + " " + "debt_dir_repay_exact_stage_note".localized
    }

    private var directionSymbol: String {
        CreateDebtDirectionCopy.symbol(for: .theyOweMe)
    }

    /// The title, period and note all reach the counterparty — they are copied
    /// verbatim into the acceptance document — so all three are screened, and
    /// each carries its own notice rather than one banner for the card.
    private func contentNotice(for text: String, field: String) -> ComposerContentNotice? {
        ComposerContentCheck.notice(for: text, field: field, refusedFields: refusedContentFields)
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            CreateDebtDraftField(
                title: "title".localized,
                placeholder: "placeholder_loan".localized,
                text: $draft.title,
                palette: palette,
                focusedField: focusedField,
                focusValue: .title,
                submitLabel: .next,
                // `title` is `max:255` server-side; without the clamp the only
                // thing that said so was a 422 on a finished form.
                characterLimit: CreateDebtFieldLimits.title,
                contentNotice: contentNotice(
                    for: draft.title,
                    field: ComposerContentCheck.Field.title
                ),
                onSubmit: { focusedField.wrappedValue = .amount }
            )

            // A borrower knows the total they took, not the per-head share, so
            // the hero asks for the total and derives the rest.
            CreateDebtAmountHero(
                title: "total_amount".localized,
                text: $draft.totalAmount,
                currencyCode: draft.currencyCode,
                palette: palette,
                isEditable: draft.splitType == .equal,
                readOnlyValue: draft.totalAmountDigitsText,
                focusedField: focusedField
            )

            if draft.splitType == .equal, let perMemberText = draft.perMemberAmountPreviewText {
                Divider()

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                        perMemberLabel
                        Spacer(minLength: AppSpacing.medium)
                        derivedAmount(perMemberText, alignment: .trailing)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        perMemberLabel
                        derivedAmount(perMemberText, alignment: .leading)
                    }
                }

                // §11.3's explicit headcount: the denominator in plain words
                // ("N kishi boʻlinadi"), so a creditor choice that shrinks the
                // debtor list changes a NUMBER the user can see, never just a
                // silently different share. No +1 — unlike the expense form's
                // payer, a group-debt creditor is not a participant.
                if !draft.selectedLenderIds.isEmpty {
                    Text(String(
                        format: "debt_split_headcount".localized,
                        draft.selectedLenderIds.count
                    ))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // The total does not divide into identical legal shares, so the
                // debt has to be recorded as a custom split — the EQUAL wire
                // shape carries one `per_member_amount` for everybody
                // (`CreateDebtRequest.php:60-74`). Saying it here is the whole
                // point: the form used to reshape the request silently and the
                // finished debt then reported a split type nobody picked.
                if let remainderNotice = draft.equalSplitRemainderNotice {
                    Text(remainderNotice)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            // Who is owed comes before who owes: the group shape carries no
            // direction field, so `creditor_id` is the only thing that states it.
            CreateDebtCreditorPicker(
                selection: Binding(
                    get: { draft.creditorId },
                    // Through the draft's own mutator so the chosen creditor also
                    // leaves the participant list — the server refuses a debt where
                    // they are both.
                    set: { draft.setCreditor($0) }
                ),
                members: creditorCandidates,
                currentUserId: currentUserId,
                didExcludeDebtor: draft.didExcludeCreditorFromDebtors,
                palette: palette
            )

            CreateDebtLenderPickerButton(
                lenderNames: selectedLenderNames,
                summary: lendersSummaryText,
                palette: palette,
                onSelectLenders: onSelectLenders
            )

            // No direction picker here — a group debt has no `direction` on the
            // wire; the creditor picker above carries the whole statement. The
            // picker that used to sit in this slot never changed the direction at
            // all, it only rewrote the settlement mode.
            if let directionText {
                Label(directionText, systemImage: directionSymbol)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // The settlement rule is not a secondary choice: it decides whether
            // the money ever has to come back. COLLECT_ONLY closes when the
            // amount is handed over, while REPAY_EXACT opens a reverse
            // obligation and holds the debtor to returning the exact sum. A
            // to'yona contribution recorded on the default therefore became a
            // binding return obligation that nobody was ever shown, because the
            // picker sat inside a collapsed More Options. It now reads directly
            // after the direction note, in order of consequence, and it carries
            // its own plain-language caption.
            CreateDebtModePicker(
                title: "label_mode".localized,
                selection: $draft.mode,
                palette: palette
            )

            DisclosureGroup(isExpanded: $showsOptions) {
                VStack(spacing: AppSpacing.large) {
                    CreateDebtSplitPicker(
                        title: "split_type".localized,
                        selection: $draft.splitType,
                        palette: palette
                    )

                    CreateDebtCurrencyPicker(
                        selection: $draft.currencyCode,
                        options: currencyOptions,
                        palette: palette
                    )

                    // Period and Due date sat side by side with nothing telling
                    // them apart, and both end up as separate labelled lines in
                    // the signed acceptance document. The placeholder is now the
                    // duration example rather than "April 2026", which read as a
                    // date and made the two fields look interchangeable.
                    CreateDebtDraftField(
                        title: "label_period".localized,
                        placeholder: "placeholder_duration_months".localized,
                        text: $draft.period,
                        palette: palette,
                        focusedField: focusedField,
                        focusValue: .period,
                        submitLabel: .next,
                        characterLimit: CreateDebtFieldLimits.period,
                        caption: "caption_period_hint".localized,
                        contentNotice: contentNotice(
                            for: draft.period,
                            field: ComposerContentCheck.Field.period
                        ),
                        onSubmit: { focusedField.wrappedValue = .note }
                    )

                    AppDueDateField(
                        title: "label_due_date".localized,
                        isoDate: $draft.dueDate,
                        titleColor: palette.textSecondary,
                        caption: "caption_due_date_hint".localized
                    )

                    // The API carries `note` all the way into the acceptance
                    // document the counterparty signs, and that document has a
                    // "Note" line — blank on every debt ever created here,
                    // because no form offered the field.
                    CreateDebtDraftField(
                        title: "label_note_optional".localized,
                        placeholder: "placeholder_note".localized,
                        text: $draft.note,
                        palette: palette,
                        focusedField: focusedField,
                        focusValue: .note,
                        submitLabel: .done,
                        // `note` is `max:2000` since the content-safety release
                        // (`CreateDebtRequest.php:47`). It was unbounded here, so
                        // a pasted paragraph reached the server and came back as
                        // a field-less "Check the details" on a finished form.
                        characterLimit: CreateDebtFieldLimits.note,
                        multiline: true,
                        contentNotice: contentNotice(
                            for: draft.note,
                            field: ComposerContentCheck.Field.note
                        )
                    )
                }
                .padding(.top, AppSpacing.large)
            } label: {
                Label("label_more_options".localized, systemImage: "slider.horizontal.3")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .tint(AppColors.primary)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
        // The card grows and shrinks as rows resolve; it should not jump.
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.splitType)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.perMemberAmountPreviewText)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.equalSplitRemainderNotice)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.selectedMemberIds)
        // §11.3: the creditor choice reshuffles the debtor list; the summary
        // row's shrink must move, not jump.
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.creditorId)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.mode)
    }

    private var perMemberLabel: some View {
        Text("per_member_amount".localized)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.textSecondary)
    }

    private func derivedAmount(_ value: String, alignment: TextAlignment) -> some View {
        Text(value)
            .font(.title3.weight(.bold))
            .numericMoney(value)
            .foregroundStyle(.primary)
            .multilineTextAlignment(alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .trailing ? .trailing : .leading)
    }
}

struct CreateDebtCustomAmountsSection: View {
    let selectedMemberIds: [Int]
    @Binding var customAmountInputs: [Int: String]
    let lenderNamesById: [Int: String]
    /// The draft's currency. Every per-person figure here is submitted as its own
    /// `planned_amount` string, so each field has to run the same currency
    /// fraction rule the Total hero does.
    var currencyCode: String = "UZS"
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "custom_amounts".localized)

            ForEach(Array(selectedMemberIds.enumerated()), id: \.element) { index, userId in
                if index > 0 {
                    Divider()
                }

                CreateDebtCustomAmountRow(
                    displayName: lenderNamesById[userId] ?? "member".localized,
                    amountText: Binding(
                        get: { customAmountInputs[userId] ?? "" },
                        set: { customAmountInputs[userId] = $0 }
                    ),
                    currencyCode: currencyCode,
                    palette: palette
                )
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

/// §0.0.21 / §13: up to two people who saw the two parties agree.
///
/// Create-only by contract, not by choice. The array is inside the HASHED
/// content, so a debt with witnesses hashes differently from the same debt
/// without: they can only be named before the acceptance document is signed,
/// and no later screen may offer to add, edit or remove one.
///
/// The footer carries all three non-obvious rules, and the last of them is the
/// reason the section exists in this shape at all: a name-and-phone form that
/// says nothing else reads exactly like an invitation, and a witness receives
/// NOTHING — no SMS, no account, no notification, and the phone is never
/// dialled by anything. They are attestation lines, not parties.
struct CreateDebtWitnessesSection: View {
    @Binding var witnesses: [DebtWitnessDraft]
    let palette: ChatPalette
    /// Surfaced by the draft (`witnessValidationMessage`) when a row carries a
    /// phone and no name — the one combination the server's required `name`
    /// cannot accept and the one the form must not silently drop.
    var validationMessage: String? = nil

    private var canAdd: Bool {
        DebtWitnessDrafting.canAdd(witnesses)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "debt_witnesses_title".localized)

            ForEach($witnesses) { $witness in
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    TextField(
                        "",
                        text: $witness.name.composerClamped(to: DebtWitness.nameLimit),
                        prompt: Text("debt_witness_name_placeholder".localized)
                            .foregroundColor(palette.textSecondary)
                    )
                    .textContentType(.name)
                    .frame(minHeight: 44)

                    TextField(
                        "",
                        text: $witness.phone,
                        prompt: Text("debt_witness_phone_placeholder".localized)
                            .foregroundColor(palette.textSecondary)
                    )
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .frame(minHeight: 44)

                    Button(role: .destructive) {
                        witnesses.removeAll { $0.id == witness.id }
                    } label: {
                        Label("debt_witness_remove".localized, systemImage: "minus.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppColors.error)
                    // The label doubles as the accessibility name; without a
                    // content shape a glass/plain button's tap target collapses
                    // to the text rect.
                    .contentShape(Rectangle())
                }
                .padding(.vertical, AppSpacing.xSmall)

                if witness.id != witnesses.last?.id {
                    Divider()
                }
            }

            Button {
                witnesses.append(DebtWitnessDraft())
            } label: {
                Label("debt_witness_add".localized, systemImage: "person.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(canAdd ? AppColors.primary : palette.textSecondary)
            .contentShape(Rectangle())
            .disabled(!canAdd)

            // A disabled control that never says why reads as a broken form —
            // the same rule `disabledReason` applies to the CTA.
            if !canAdd {
                Text("debt_witnesses_limit_note".localized)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let validationMessage {
                Label(validationMessage, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(AppColors.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
            }

            Text("debt_witnesses_hint".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct CreateDebtLenderPickerButton: View {
    let lenderNames: [String]
    let summary: String
    let palette: ChatPalette
    let onSelectLenders: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var visibleAvatarNames: [String] {
        Array(lenderNames.prefix(4))
    }

    var body: some View {
        Button(action: onSelectLenders) {
            // Creating a debt against the wrong person is this screen's worst
            // error, so the names must stay readable at every text size — and a
            // scaled-up "Edit" beside them takes enough of the row to break a
            // name mid-word. The affordance drops below the names instead.
            AppAdaptiveMoneyRow(verticalAlignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("lenders".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)

                    Text(summary)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if !lenderNames.isEmpty {
                        HStack(spacing: -AppSpacing.xSmall) {
                            ForEach(Array(visibleAvatarNames.enumerated()), id: \.offset) { _, name in
                                AppAvatar(name: name, size: AppIconSize.small)
                                    .overlay(
                                        Circle().stroke(palette.surfaceAlt, lineWidth: 2)
                                    )
                            }

                            if lenderNames.count > visibleAvatarNames.count {
                                Text("+\(lenderNames.count - visibleAvatarNames.count)")
                                    .font(.footnote.weight(.bold))
                                    .numericMoney(lenderNames.count)
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.leading, AppSpacing.small)
                            }
                        }
                        .padding(.top, 2)
                    }
                }
            } trailing: { _ in
                // A modal picker is not a navigation push, so the affordance
                // says "edit" rather than pointing forward.
                if lenderNames.isEmpty {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.title3.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppColors.primary)
                } else {
                    Text("edit".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .frame(minHeight: 64)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("lenders".localized)
        .accessibilityValue(summary)
    }
}

private struct CreateDebtCustomAmountRow: View {
    let displayName: String
    @Binding var amountText: String
    var currencyCode: String = "UZS"
    let palette: ChatPalette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.medium) {
                name
                Spacer(minLength: AppSpacing.medium)
                amountField
                    .frame(minWidth: 112, idealWidth: 140, maxWidth: 160)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                name
                amountField
            }
        }
        .padding(.vertical, AppSpacing.xSmall)
    }

    private var name: some View {
        Text(displayName)
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
    }

    private var amountField: some View {
        TextField("0", text: $amountText)
            .font(.body.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: AppIconSize.control)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            .keyboardType(.decimalPad)
            // The person's name is the only thing naming this field on screen.
            .accessibilityLabel(displayName)
            // The one shared pass, exactly as the sibling expense custom-share row
            // runs it (CreateExpenseSections.swift:340-368): currency fraction rule
            // first, then the domain ceiling, then grouping. It used to be grouping
            // only, so a `.decimalPad` comma on a ru/uz keyboard let "100,50" be
            // typed for a UZS lender, travel as "100.50" and come back
            // `422 amount.sub_unit_not_allowed` — while the Total hero one card up
            // refused the same keystroke. There is no per-row cap: in custom split
            // the total is DERIVED from these rows, so no bill figure exists to
            // clamp an individual share against.
            .onChange(of: amountText) { newValue in
                let normalized = MoneyInput.normalizedForDisplay(
                    newValue,
                    currencyCode: currencyCode
                )
                if normalized != newValue {
                    amountText = normalized
                }
            }
            // The currency picker lives under More Options and can move while these
            // rows are on screen, so a share typed under USD must not keep its cents
            // into UZS.
            .onChange(of: currencyCode) { newCode in
                let normalized = MoneyInput.normalizedForDisplay(amountText, currencyCode: newCode)
                if normalized != amountText {
                    amountText = normalized
                }
            }
            .onAppear {
                amountText = MoneyInput.normalizedForDisplay(amountText, currencyCode: currencyCode)
            }
    }
}
