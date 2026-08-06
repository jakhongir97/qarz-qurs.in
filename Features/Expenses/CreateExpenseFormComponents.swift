import SwiftUI
import UIKit

struct CreateExpenseDraftField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let currencyCode: String
    let palette: ChatPalette
    var keyboard: UIKeyboardType = .default
    var showCurrency: Bool = false
    var focusedField: FocusState<CreateExpenseView.FocusField?>.Binding
    var isTitleField: Bool = false
    /// Focus identity for non-title fields (the amount field opts in so the
    /// title's Return key can advance straight to it).
    var focusCase: CreateExpenseView.FocusField? = nil
    /// One line saying what the field is for. Period and Due date sit next to
    /// each other under More Options with nothing telling them apart.
    var caption: String? = nil
    /// The endpoint's own `max:` for this field, from `CreateDebtFieldLimits`.
    ///
    /// This component had no clamp of any kind while its debt-sheet twin had one,
    /// so the same 255-character title was stopped at the field on one screen and
    /// bounced back as an unattributed 422 on the other. The amount field passes
    /// nil: it is money, and `MoneyInput` already holds its ceiling.
    var characterLimit: Int? = nil
    /// The client's advisory content warning, or the server's refusal of this
    /// exact field. Never gates the CTA (handoff §13.8.2).
    var contentNotice: ComposerContentNotice? = nil

    private var clampedText: Binding<String> {
        $text.composerClamped(to: characterLimit)
    }

    private var counterText: String? {
        ComposerTextClamp.counterText(for: text, limit: characterLimit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                // The caller composes the currency into the title through a
                // format string; substituting inside a translation would break
                // the moment a translator drops the literal code.
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                if showCurrency {
                    CreateExpenseCurrencyBadge(currencyCode: currencyCode, palette: palette)
                }
            }

            if isTitleField {
                TextField("", text: clampedText, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
                    .modifier(
                        CreateExpenseFieldChrome(
                            palette: palette,
                            keyboard: keyboard,
                            isAmount: false
                        )
                    )
                    .focused(focusedField, equals: .title)
                    // Let the most-used create flow be finished thumb-to-thumb:
                    // Return on the title jumps to the amount, matching the
                    // sibling debt form.
                    .submitLabel(.next)
                    .onSubmit { focusedField.wrappedValue = .amount }
            } else {
                TextField(
                    "",
                    text: clampedText,
                    prompt: Text(placeholder).foregroundColor(
                        showCurrency ? AppColors.onPrimary.opacity(0.62) : palette.textSecondary
                    )
                )
                    .modifier(
                        CreateExpenseFieldChrome(
                            palette: palette,
                            keyboard: keyboard,
                            isAmount: showCurrency
                        )
                    )
                    .modifier(CreateExpenseOptionalFocus(binding: focusedField, value: focusCase))
                    // A caption above a field is not a name VoiceOver reads,
                    // and the "0" placeholder would otherwise become the label.
                    .accessibilityLabel(title)
                    // Six- and seven-digit soʻm sums are unreadable ungrouped,
                    // and the total under this field is already grouped. The one
                    // shared pass does all of it — currency fraction rule (the
                    // .decimalPad offers a separator on every locale, and "12.34"
                    // soʻm is unpayable), domain ceiling, then grouping — so the
                    // rule lives in exactly one place. The money parser strips
                    // spaces, so the grouped value round-trips on submit.
                    .onChange(of: text) { newValue in
                        guard showCurrency else { return }
                        let normalized = MoneyInput.normalizedForDisplay(
                            newValue,
                            currencyCode: currencyCode
                        )
                        if normalized != newValue {
                            text = normalized
                        }
                    }
                    // Without this an amount typed under USD keeps its cents
                    // after the picker moves to UZS, and the stale "12.34" is
                    // what gets submitted (422 amount.sub_unit_not_allowed).
                    .onChange(of: currencyCode) { newCode in
                        guard showCurrency else { return }
                        let normalized = MoneyInput.normalizedForDisplay(text, currencyCode: newCode)
                        if normalized != text {
                            text = normalized
                        }
                    }
                    .onAppear {
                        guard showCurrency else { return }
                        text = MoneyInput.normalizedForDisplay(text, currencyCode: currencyCode)
                    }
            }

            if caption != nil || counterText != nil {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                    if let caption {
                        Text(caption)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Spacer(minLength: 0)
                    }

                    if let counterText {
                        Text(counterText)
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                            // A live hint on a field the user is already reading;
                            // VoiceOver gets the cap through the field's own value.
                            .accessibilityHidden(true)
                    }
                }
            }

            if let contentNotice {
                ComposerContentNoticeLabel(notice: contentNotice)
            }
        }
    }
}

struct CreateExpenseCurrencyPicker: View {
    @Binding var selection: String
    let options: [String]
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("label_currency".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            // The control sits flat under its caption: a gray pill around a gray
            // segmented control inside a white card is three nested surfaces,
            // and the extra chrome only shrinks the segments' hit area.
            CurrencyPickerControl(
                selection: $selection,
                options: options,
                title: "label_currency".localized
            )
        }
        // Switching the money currency is a deliberate choice; give it the
        // same light selection tick the split control gets.
        .expenseSelectionFeedback(selection)
    }
}

struct CreateExpenseSplitPicker: View {
    @Binding var selection: SplitType
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("split_type".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker("split_type".localized, selection: $selection) {
                ForEach(SplitType.allCases, id: \.self) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)
        }
        // Equal vs Custom reshapes the form below it — a light tick confirms
        // the segment landed.
        .expenseSelectionFeedback(selection)
    }
}

/// Lets the creator name who actually paid the whole bill up front, so an
/// "everyone owes one person" expense (a shared rent handed to the landlord by a
/// single flatmate, the group dinner one person covers) is representable instead
/// of being forced into "the creator paid". The choices are exactly the
/// expense's participants; leaving it on "you" keeps the implicit default the
/// backend already applies, so an untouched form behaves as before.
struct CreateExpensePayerPicker: View {
    let participantIds: [Int]
    let participantNamesById: [Int: String]
    let currentUserId: Int?
    @Binding var paidByUserId: Int?
    let palette: ChatPalette

    // The picker binds to a non-optional identity so "you" (the implicit
    // default) is a real, selectable row; it maps back to `nil` on the draft so
    // an untouched form sends no explicit payer.
    private var selectionBinding: Binding<Int> {
        Binding(
            get: { paidByUserId ?? (currentUserId ?? sentinel) },
            set: { newValue in
                paidByUserId = (newValue == currentUserId) ? nil : newValue
            }
        )
    }

    private let sentinel = Int.min

    private func label(for participantId: Int) -> String {
        if participantId == currentUserId { return "you".localized }
        return participantNamesById[participantId]
            ?? String(format: "user_format".localized, "\(participantId)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("expense_paid_by".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker("expense_paid_by".localized, selection: selectionBinding) {
                ForEach(participantIds, id: \.self) { participantId in
                    Text(label(for: participantId)).tag(participantId)
                }
            }
            .pickerStyle(.menu)
            .tint(AppColors.primary)
        }
        .expenseSelectionFeedback(paidByUserId)
    }
}

struct CreateExpenseCurrencyBadge: View {
    let currencyCode: String
    let palette: ChatPalette

    var body: some View {
        Text(currencyCode)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
    }
}

struct CreateExpenseFieldChrome: ViewModifier {
    let palette: ChatPalette
    let keyboard: UIKeyboardType
    let isAmount: Bool

    func body(content: Content) -> some View {
        content
            .font(isAmount ? .system(.largeTitle, design: .rounded, weight: .bold) : .body.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(isAmount ? AppColors.onPrimary : Color.primary)
            // Caret/selection must contrast with the inverse amount surface.
            .tint(isAmount ? AppColors.onPrimary : AppColors.primary)
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: isAmount ? 82 : 58)
            .background(isAmount ? AppColors.primary : palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(isAmount ? AppColors.primary : palette.border, lineWidth: 0.75)
            )
            .keyboardType(keyboard)
    }
}

/// Binds a field to a focus identity only when one is supplied, so the shared
/// non-title `CreateExpenseDraftField` (amount and period both flow through it)
/// can claim `.amount` without the period field colliding on the same value.
private struct CreateExpenseOptionalFocus: ViewModifier {
    let binding: FocusState<CreateExpenseView.FocusField?>.Binding
    let value: CreateExpenseView.FocusField?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let value {
            content.focused(binding, equals: value)
        } else {
            content
        }
    }
}

// MARK: - Feature-local craft helpers

/// Light selection tick for the expense flow's choice controls (currency and
/// split pickers, participant rows). The modern `.sensoryFeedback` fires the
/// system selection haptic on iOS 17+; the deployment floor (iOS 16) falls back
/// to the shared `AppHaptics.selection()` driven off the same value change.
private struct ExpenseSelectionFeedbackModifier<Value: Equatable>: ViewModifier {
    let value: Value

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content.sensoryFeedback(.selection, trigger: value)
        } else {
            content.onChange(of: value) { _ in AppHaptics.selection() }
        }
    }
}

extension View {
    func expenseSelectionFeedback<Value: Equatable>(_ value: Value) -> some View {
        modifier(ExpenseSelectionFeedbackModifier(value: value))
    }

    /// Cross-fades an SF Symbol whose name tracks state (status glyphs, the
    /// paid/open payment mark) on iOS 17+, and is a no-op below the API floor.
    @ViewBuilder
    func expenseSymbolReplaceTransition() -> some View {
        if #available(iOS 17, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }
}
