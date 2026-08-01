import SwiftUI

/// This screen records a cash handover that the receiver still has to confirm;
/// it does not send money. That has to be said where the payer starts typing,
/// not discovered as a badge on the review card one tap before the commit.
struct PayFlowChannelHint: View {
    let colorScheme: ColorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: AppSpacing.small) {
            Image(systemName: "banknote")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                // "Cash payment", not the bare "Cash" chip: this line is the
                // first thing the payer reads, so it has to name the act.
                Text("type_cash_payment".localized)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)

                Text("pay_cash_confirmation_desc".localized)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// How late one payable item is, in the same words and the same pill the debt
/// and expense screens already use (`ObligationOverduePresentation` /
/// `AppStatusPill`), so lateness never reads two ways on two screens.
///
/// Only real lateness is stated. `current` and `unpaid_no_due_date` are
/// informational buckets, and stamping "Current" on every row of the picker
/// would bury the one signal worth acting on — the item that is three months
/// late — under wallpaper. The payer is already here to settle something;
/// being told an item is on time changes nothing they can choose differently.
///
/// The day count is carried by the accessibility label rather than the pill:
/// the picker rows are one line of money each, and a capsule that wraps to
/// "31-60 days overdue · 45 days" pushes the amount off the row.
struct PayFlowOverdueLine: View {
    let metadata: OverdueMetadata?

    var body: some View {
        if let presentation = ObligationOverduePresentation.make(from: metadata),
           presentation.severity != .informational {
            AppStatusPill(
                presentation.title,
                systemImage: presentation.systemImage,
                tint: presentation.tint
            )
            // A long localized band ("Просрочено больше трёх месяцев") truncates
            // rather than char-stacking when the amount claims the row.
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(presentation.accessibilityText)
        }
    }
}

/// Quick-pay opens the sheet with the obligation pre-chosen; the payer still
/// deserves to see who and what they are about to pay before typing a number.
struct PayFlowFixedTargetContextCard: View {
    let colorScheme: ColorScheme
    let option: PayTargetOption
    let amountText: (Int, String) -> String

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("label_target".localized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                    targetDescription(palette: palette)
                    Spacer(minLength: AppSpacing.small)
                    remainingAmount(palette: palette, alignment: .trailing)
                }

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    targetDescription(palette: palette)
                    remainingAmount(palette: palette, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .combine)
    }

    private func targetDescription(palette: ChatPalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(option.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = option.subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The one fact about this obligation the payer cannot get anywhere
            // else in the sheet, and the reason quick-pay was opened at all.
            PayFlowOverdueLine(metadata: option.overdue)
                .padding(.top, AppSpacing.xSmall)
        }
    }

    private func remainingAmount(palette: ChatPalette, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(amountText(option.remainingAmount, option.currencyCode))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                // A large balance shrinks to fit rather than wrapping or
                // truncating when the target title claims most of the row.
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text("label_left".localized)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
    }
}

struct PayFlowAmountCard: View {
    let colorScheme: ColorScheme
    @Binding var amountText: String
    let isAmountRequired: Bool
    let guidance: String?
    let currencyCode: String
    let autoFocusAmountField: Bool
    /// Outstanding balance in minor units for the single obligation being paid,
    /// in the *same* currency as the amount field. `nil` when there is no single
    /// cap to enforce (paying across all items, or paying in a converted
    /// currency where the remaining has no 1:1 comparison here).
    var overpaymentCapMinor: Int? = nil

    @FocusState private var isAmountFieldFocused: Bool

    /// Set when the last edit tried to record more than is owed and was pulled
    /// back to the cap, so the field can say why the number changed under the
    /// payer's cursor instead of silently rewriting it.
    @State private var didCapOverpayment = false

    /// Grouping spaces make VoiceOver read "12 000" as two numbers.
    private var accessibleAmountValue: String {
        let digits = amountText.replacingOccurrences(of: " ", with: "")
        return digits.isEmpty ? "0" : digits
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // One sentence-case label in every mode; the currency lives as a
            // live suffix on the field and the optional-hint in the caption,
            // never baked into the label string.
            Text("label_amount".localized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                // The caption is decoration for VoiceOver: the field itself
                // carries the label, so the two must not be read as siblings.
                .accessibilityHidden(true)

            // The suffix is a fixed three-letter code and the field is the
            // largest type on the screen, so at an accessibility size "UZS" at
            // title3 claims half the card and the payer types a seven-digit soʻm
            // amount through a two-digit window. Stacked, the field keeps the
            // full width and the code reads as a caption under it.
            AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
                TextField("0", text: $amountText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .keyboardType(.decimalPad)
                    .focused($isAmountFieldFocused)
                    // Without this the placeholder becomes the label and the
                    // most important field in the app announces itself as "0".
                    .accessibilityLabel(String(format: "a11y_pay_amount_field".localized, currencyCode))
                    .accessibilityValue(accessibleAmountValue)
                    .accessibilityHint(guidance ?? "")
            } trailing: { _ in
                Text(currencyCode)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, AppSpacing.large)
            .frame(minHeight: 72)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.border)
                    .frame(height: 1)
            }

            if didCapOverpayment {
                Text("pay_amount_capped_remaining".localized)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isStaticText)
            }

            if let guidance {
                Text(guidance)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
        .onChange(of: amountText) { newValue in
            applyMoneyRules(to: newValue, currencyCode: currencyCode)
        }
        // The payer can change the pay currency under a typed amount, and the
        // sanitizer only ever saw the keystrokes: "12.34" entered as USD stayed
        // "12.34" after a switch to UZS and was submitted as a fractional soʻm
        // (422 amount.sub_unit_not_allowed).
        .onChange(of: currencyCode) { newCode in
            applyMoneyRules(to: amountText, currencyCode: newCode)
        }
        // The cap itself arrives late. Quick-pay seeds the field from the
        // caller's snapshot, but the outstanding balance it is measured against
        // comes from /me/balances, which lands after this card is already on
        // screen — so `overpaymentCapMinor` goes nil → figure without the text
        // or the currency moving, and the pre-filled amount was never run past
        // it. The payer reached review with more than is owed and the server
        // refused it (obligation.payment_exceeds_remaining), which is the exact
        // failure the cap exists to prevent. Same reason the currencyCode
        // observer exists: this pass's inputs can move without the text moving.
        .onChange(of: overpaymentCapMinor) { _ in
            applyMoneyRules(to: amountText, currencyCode: currencyCode)
        }
        .onAppear {
            applyMoneyRules(to: amountText, currencyCode: currencyCode)
        }
        // Presentation-safe autofocus: yield once so the field is in the
        // hierarchy and the sheet has settled, instead of the fragile
        // asyncAfter delay. scrollDismissesKeyboard + keyboardToolbar on the
        // enclosing scroll (PayFlowScreen) give the decimalPad its exit.
        .task {
            guard autoFocusAmountField else { return }
            await Task.yield()
            isAmountFieldFocused = true
        }
    }

    /// The one money pass this field runs — currency fraction rule, domain
    /// ceiling, outstanding-balance cap, live grouping — driven by both the text
    /// and the currency so neither can go stale behind the other.
    ///
    /// The "capped to what's left" notice is raised only when the *outstanding
    /// balance* is what moved the number, which is why the same text is
    /// normalized a second time without the cap: with no obligation to compare
    /// against, a value pulled back off the domain ceiling is not an
    /// overpayment, and saying so would name the wrong reason.
    private func applyMoneyRules(to value: String, currencyCode: String) {
        let normalized = MoneyInput.normalizedForDisplay(
            value,
            currencyCode: currencyCode,
            capMinor: overpaymentCapMinor
        )
        let withoutCap = MoneyInput.normalizedForDisplay(value, currencyCode: currencyCode)
        let wasCapped = overpaymentCapMinor != nil && normalized != withoutCap
        if wasCapped != didCapOverpayment {
            didCapOverpayment = wasCapped
        }
        if normalized != amountText {
            amountText = normalized
        }
    }
}

struct PayFlowPreferencesCard: View {
    let colorScheme: ColorScheme
    @Binding var payCurrencySelection: String
    @Binding var sourceCurrencySelection: String
    let currencyOptions: [String]
    let isSourceCurrencyLocked: Bool
    /// What "Default" actually resolves to, so the payer never has to guess
    /// which currency the number they typed is in.
    let defaultPayCurrencyCode: String
    /// The server has just refused with `payment.multi_currency_not_supported`.
    /// The row below is the only control that resolves it, so it stops being one
    /// of two look-alike pickers and says out loud that it is the answer.
    var highlightsSourceCurrency: Bool = false

    private var defaultOptionTitle: String {
        String(format: "option_default_currency_resolved".localized, defaultPayCurrencyCode)
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("pay_currency_section_title".localized)
                .font(.headline)
                .foregroundStyle(.primary)

            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: "label_pay_currency".localized
            ) {
                // "Default (UZS)" is a routing tag, not a currency, so it is
                // passed as a leading option: it has to stay reachable when the
                // control becomes a searchable sheet at the backend's 76 codes.
                CurrencyPickerControl(
                    selection: $payCurrencySelection,
                    options: currencyOptions,
                    title: "label_pay_currency".localized,
                    leadingOptions: [
                        CurrencyPickerLeadingOption(tag: "DEFAULT", title: defaultOptionTitle)
                    ],
                    allowsSegmented: false
                )
                .paySelectionFeedback(payCurrencySelection)
            }

            Divider()

            // NOT "Debt currency (optional)". A payer reading "The selected items
            // use different currencies" reaches for "Pay in", because nothing in
            // the old label reads as the answer to that sentence — and "Pay in"
            // changes nothing, since the 409 is decided by the obligations' own
            // currencies and only `source_currency_code` filters them. Naming the
            // row for what it selects (which debts) rather than for the field it
            // sends closes that gap.
            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: isSourceCurrencyLocked
                    ? "label_source_currency".localized
                    : "label_which_debts_to_pay".localized
            ) {
                if isSourceCurrencyLocked {
                    Text(sourceCurrencySelection == "AUTO" ? "option_auto".localized : sourceCurrencySelection)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                } else {
                    CurrencyPickerControl(
                        selection: $sourceCurrencySelection,
                        options: currencyOptions,
                        title: "label_which_debts_to_pay".localized,
                        leadingOptions: [
                            CurrencyPickerLeadingOption(tag: "AUTO", title: "option_auto".localized)
                        ],
                        allowsSegmented: false
                    )
                    .paySelectionFeedback(sourceCurrencySelection)
                }
            }
            .padding(.horizontal, highlightsSourceCurrency ? AppSpacing.small : 0)
            .padding(.vertical, highlightsSourceCurrency ? AppSpacing.small : 0)
            .background {
                if highlightsSourceCurrency {
                    RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        .fill(AppColors.errorSoft)
                }
            }

            // The refusal names this row; the row has to answer back, or the
            // payer is left matching a banner two cards up against two pickers
            // that look alike.
            if highlightsSourceCurrency, !isSourceCurrencyLocked {
                Text("pay_multi_currency_row_hint".localized)
                    .font(.footnote)
                    .foregroundStyle(AppColors.error)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Two currency pickers with no stated consequence is a config
            // panel; one line makes the money outcome predictable.
            Text("pay_currency_conversion_note".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct PayFlowModeCard: View {
    let colorScheme: ColorScheme
    @Binding var mode: PayMode

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("label_pay_mode".localized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker("label_mode".localized, selection: $mode) {
                Text("mode_all".localized).tag(PayMode.all)
                Text("mode_target".localized).tag(PayMode.target)
            }
            .pickerStyle(.segmented)
            .padding(3)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            .paySelectionFeedback(mode)

            Text(mode == .all ? "desc_auto_allocate".localized : "desc_target_payment".localized)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct PayFlowTargetCard: View {
    let colorScheme: ColorScheme
    @Binding var targetType: ObligationSourceType
    let isLoadingTargets: Bool
    let filteredTargetOptions: [PayTargetOption]
    @Binding var selectedTargetOptionId: String?
    let targetLoadError: String?
    let amountText: (Int, String) -> String
    let onSelectOption: (PayTargetOption) -> Void
    let onRetryTargets: () -> Void

    private var loadErrorMessage: String? {
        guard let trimmed = targetLoadError?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("label_target".localized)
                .font(.headline)
                .foregroundStyle(.primary)

            Menu {
                targetTypeButton("type_debt".localized, type: .debt)
                targetTypeButton("type_expense".localized, type: .expense)
                targetTypeButton("type_bundle".localized, type: .expenseBundle)
                targetTypeButton("label_consolidation".localized, type: .consolidation)
            } label: {
                HStack(spacing: AppSpacing.medium) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("label_type".localized)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)

                        Text(targetTypeTitle)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                    }

                    Spacer(minLength: AppSpacing.small)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, AppSpacing.medium)
                .frame(minHeight: 56)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .paySelectionFeedback(targetType)
            .accessibilityLabel("label_type".localized)
            .accessibilityValue(targetTypeTitle)

            // An empty list caused by a failed fetch must never read as
            // "nothing to pay": the banner replaces it and carries the retry
            // that was previously reachable only by toggling the mode control.
            if let loadError = loadErrorMessage, filteredTargetOptions.isEmpty, !isLoadingTargets {
                AppErrorBanner(message: loadError, onRetry: onRetryTargets)
            } else {
                PayFlowTargetContent(
                    palette: palette,
                    isLoadingTargets: isLoadingTargets,
                    filteredTargetOptions: filteredTargetOptions,
                    selectedTargetOptionId: $selectedTargetOptionId,
                    amountText: amountText,
                    onSelectOption: onSelectOption
                )

                if let loadError = loadErrorMessage {
                    AppErrorBanner(message: loadError, onRetry: onRetryTargets)
                }
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private var targetTypeTitle: String {
        switch targetType {
        case .debt:
            return "type_debt".localized
        case .expense:
            return "type_expense".localized
        case .expenseBundle:
            return "type_bundle".localized
        case .borrowRequest:
            return "menu_borrow_request".localized
        case .consolidation:
            return "label_consolidation".localized
        }
    }

    private func targetTypeButton(_ title: String, type: ObligationSourceType) -> some View {
        Button {
            targetType = type
        } label: {
            if targetType == type {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }
}

private struct PayFlowMenuPreferenceRow<Content: View>: View {
    let colorScheme: ColorScheme
    let title: String
    let content: Content

    init(
        colorScheme: ColorScheme,
        title: String,
        @ViewBuilder content: () -> Content
    ) {
        self.colorScheme = colorScheme
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            // A control, not a figure, but it starves the label the same way: at
            // an accessibility size "Qaysi qarzlarni to'lash" beside a
            // "Default (UZS)" trigger is left a couple of characters, and the row
            // whose whole job is to say WHICH debts are being paid stops saying it.
            AppAdaptiveMoneyRow(verticalAlignment: .center, spacing: AppSpacing.small) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            } trailing: { _ in
                // One control with no column of its own, so the handed alignment
                // has nothing to align; the row places it for us.
                content
            }
            .frame(minHeight: 36)
        }
    }
}

private struct PayFlowTargetContent: View {
    let palette: ChatPalette
    let isLoadingTargets: Bool
    let filteredTargetOptions: [PayTargetOption]
    @Binding var selectedTargetOptionId: String?
    let amountText: (Int, String) -> String
    let onSelectOption: (PayTargetOption) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if isLoadingTargets {
            // Redacted rows shaped like the options that follow, so the loading
            // state reads as "the list is arriving" instead of a generic spinner.
            VStack(spacing: AppSpacing.small) {
                ForEach(0..<3, id: \.self) { _ in
                    targetOptionSkeletonRow
                }
            }
            .redacted(reason: .placeholder)
            // A label on a plain stack does not replace the children — it is
            // inherited by them — so without collapsing the stack first
            // VoiceOver walked the three placeholder rows instead of saying
            // "Loading pay items…" once. Same pair every other combined element
            // in this flow uses (PayFlowChannelHint, PayFlowFixedTargetContextCard).
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("loading_pay".localized)
        } else if filteredTargetOptions.isEmpty {
            // Guidance, not a verdict: name the way forward instead of leaving
            // the payer parked on a disabled path.
            Text("pay_no_target_items_guidance".localized)
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.medium)
                .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)
        } else {
            VStack(spacing: AppSpacing.small) {
                ForEach(filteredTargetOptions) { option in
                    PayFlowTargetOptionButton(
                        option: option,
                        palette: palette,
                        isSelected: option.id == selectedTargetOptionId,
                        amountText: amountText(option.remainingAmount, option.currencyCode)
                    ) {
                        selectedTargetOptionId = option.id
                        onSelectOption(option)
                    }
                }
            }
        }
    }

    /// A row shaped like PayFlowTargetOptionButton (title + subtitle + amount),
    /// for the loading state.
    ///
    /// Bars, not stand-in copy. The three lines were hardcoded English
    /// ("Placeholder title" / "Placeholder subtitle" / "00 000") leaning on
    /// `.redacted` to hide them; a bar cannot leak a language into a ru/uz
    /// payer's screenshot, and it is how every other skeleton in the app is
    /// built (ActivityLoadingSkeleton, ChatsLoadingSkeletonRow,
    /// PayFlowFixedTargetSkeletonCard).
    private var targetOptionSkeletonRow: some View {
        HStack(alignment: .center, spacing: AppSpacing.medium) {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                skeletonBar(width: 168, height: 17)
                skeletonBar(width: 112, height: 14)
            }

            Spacer(minLength: AppSpacing.small)

            skeletonBar(width: 72, height: 15)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .fill(palette.surfaceAlt)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
        )
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
    }

    /// `AppColors.avatarFill` rather than the `surfaceAlt` the other skeletons
    /// use: this row's own background *is* `surfaceAlt`, and a bar in the same
    /// colour as the card under it is an invisible skeleton. `avatarFill` is the
    /// token documented to keep a real step against both surfaces.
    private func skeletonBar(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
            .fill(AppColors.avatarFill)
            .frame(width: width, height: height)
    }
}

private struct PayFlowTargetOptionButton: View {
    let option: PayTargetOption
    let palette: ChatPalette
    let isSelected: Bool
    let amountText: String
    let onSelect: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: onSelect) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: AppSpacing.medium) {
                    optionDescription

                    Spacer(minLength: AppSpacing.small)

                    HStack(spacing: AppSpacing.small) {
                        amount
                        selectionIcon
                    }
                }

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    optionDescription

                    HStack(spacing: AppSpacing.small) {
                        amount
                        Spacer(minLength: AppSpacing.small)
                        selectionIcon
                    }
                }
            }
            .padding(AppSpacing.medium)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(isSelected ? AppColors.primary.opacity(0.08) : palette.surfaceAlt)
            )
            .overlay(
                // The selected accent border earns a full 1pt; the resting
                // border matches the app's card hairline weight.
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(
                        isSelected ? AppColors.primary : palette.border,
                        lineWidth: isSelected ? 1 : AppHairline.width(for: colorScheme)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        // The checkmark glyph is hidden from VoiceOver, so the selected state
        // must be carried by the trait.
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .paySelectionFeedback(isSelected)
    }

    private var optionDescription: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(option.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = option.subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // "Which of these should I settle first?" is the only question this
            // list exists to answer, and the amounts alone cannot answer it.
            PayFlowOverdueLine(metadata: option.overdue)
        }
    }

    private var amount: some View {
        Text(amountText)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary)
            // Money shrinks to fit instead of wrapping when a long option title
            // and the selection glyph squeeze the row on a narrow phone.
            .lineLimit(1)
            .minimumScaleFactor(0.72)
    }

    private var selectionIcon: some View {
        // The one selection mark: a circle that morphs into a filled checkmark.
        // The trait is carried by the button, so the glyph stays VoiceOver-hidden.
        AppSelectionGlyph(isSelected: isSelected, size: 20)
            .accessibilityHidden(true)
    }
}

private extension View {
    /// Crisp selection haptic when a picker / segmented control / selection row
    /// changes: `.selection` sensory feedback on iOS 17+, with the AppHaptics
    /// fallback in the change closure on iOS 16.
    @ViewBuilder
    func paySelectionFeedback<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self.onChange(of: value) { _ in AppHaptics.selection() }
        }
    }
}
