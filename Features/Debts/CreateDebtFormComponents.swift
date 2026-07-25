import SwiftUI
import UIKit

extension View {
    /// Selection haptic that speaks the modern `sensoryFeedback` vocabulary on
    /// iOS 17+ (fires only when the tracked value actually changes) and falls
    /// back to the manual generator inside the change closure on iOS 16.
    @ViewBuilder
    func debtSelectionFeedback<V: Equatable>(_ value: V) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self.onChange(of: value) { _ in AppHaptics.selection() }
        }
    }

    /// A state-driven SF Symbol swaps with a symbol-replace transition on
    /// iOS 17+ and gives a one-shot bounce when the tracked state changes (e.g.
    /// the moment a debt settles). The bounce is Reduce-Motion-gated; the
    /// crossfade replace is motion-tolerable and always on. No-op below iOS 17.
    func debtStatusSymbol<V: Equatable>(_ value: V) -> some View {
        modifier(DebtStatusSymbolModifier(value: value))
    }
}

private struct DebtStatusSymbolModifier<V: Equatable>: ViewModifier {
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if #available(iOS 17, *) {
            content
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: reduceMotion ? nil : Optional(value))
        } else {
            content
        }
    }
}

struct CreateDebtDraftField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let palette: ChatPalette
    var keyboard: UIKeyboardType = .default
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    let focusValue: CreateDebtView.FocusField
    var submitLabel: SubmitLabel = .return
    var onSubmit: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            TextField(
                "",
                text: $text,
                prompt: Text(placeholder).foregroundColor(palette.textSecondary)
            )
                .modifier(
                    CreateDebtFieldChrome(
                        palette: palette,
                        keyboard: keyboard,
                        isAmount: false
                    )
                )
                .focused(focusedField, equals: focusValue)
                .submitLabel(submitLabel)
                .onSubmit { onSubmit?() }
                // A caption above a field is not a name VoiceOver can read, so
                // the visible label is attached to the control itself.
                .accessibilityLabel(title)
        }
    }
}

/// The screen's one dominant money surface. It survives both split modes: the
/// borrower types the total in equal split and reads the computed total in
/// custom split, so the form never loses its financial hero.
struct CreateDebtAmountHero: View {
    let title: String
    @Binding var text: String
    let currencyCode: String
    let palette: ChatPalette
    let isEditable: Bool
    let readOnlyValue: String
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding

    private var currencyUnit: String {
        MoneyCodec.currencySymbol(for: currencyCode)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                Group {
                    if isEditable {
                        TextField(
                            "",
                            text: $text,
                            prompt: Text("0").foregroundColor(AppColors.onPrimary.opacity(0.62))
                        )
                        .focused(focusedField, equals: .amount)
                        // The currency word beside the field is decorative for
                        // VoiceOver, so the unit rides on the field's own name:
                        // otherwise the typed digits are announced with no clue
                        // which currency they are being recorded in.
                        .accessibilityLabel("\(title), \(currencyUnit)")
                    } else {
                        Text(readOnlyValue)
                            .numericMoney(readOnlyValue)
                            // A large computed total must shrink to fit the hero
                            // rather than wrap or shove the currency word off the
                            // trailing edge.
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(title)
                            .accessibilityValue("\(readOnlyValue) \(currencyUnit)")
                    }
                }
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)

                // One currency word, the same one the totals use — no chip, no
                // parenthetical in the label.
                Text(currencyUnit)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                    .accessibilityHidden(true)
            }
            .modifier(
                CreateDebtFieldChrome(
                    palette: palette,
                    keyboard: .decimalPad,
                    isAmount: true
                )
            )
            // Six- and seven-digit soʻm sums are unreadable ungrouped; group
            // them while typing, exactly as the pay flow does.
            .onChange(of: text) { newValue in
                guard isEditable else { return }
                let grouped = PayFlowAmountFormatting.grouped(newValue)
                if grouped != newValue {
                    text = grouped
                }
            }
            .onAppear {
                text = PayFlowAmountFormatting.grouped(text)
            }
        }
    }
}

/// Plain-language reading of the settlement modes. "Collect Only" and "Repay
/// Exact" are backend vocabulary; nobody can predict what either does to their
/// money from the label alone, so the choice always carries its consequence.
enum CreateDebtModeCopy {
    static func explanation(for mode: DebtMode) -> String {
        switch mode {
        case .collectOnly: return "debt_mode_collect_only_desc".localized
        case .repayExact: return "debt_mode_repay_exact_desc".localized
        }
    }
}

/// Plain-language reading of the debt's *direction*. The settlement mode is a
/// backend concept; what a person actually decides is "do they owe me, or do I
/// owe them", so the choice is presented — and explained — in exactly those
/// terms while the enum values underneath stay unchanged.
///
/// Mapping (verified against the backend `DebtModeEnum` + create actions, where
/// the creator is always the debt's `borrower_id`, i.e. the one money is given
/// to):
/// - `.collectOnly` — the other people give the creator money and owe nothing
///   back, so **they owe the creator**: "They owe me".
/// - `.repayExact`  — the creator takes the money and must return it, so the
///   **creator owes them**: "I owe them".
enum CreateDebtDirectionCopy {
    static func optionTitle(for mode: DebtMode) -> String {
        switch mode {
        case .collectOnly: return "debt_dir_they_owe".localized
        case .repayExact: return "debt_dir_i_owe".localized
        }
    }

    static func explanation(for mode: DebtMode) -> String {
        switch mode {
        case .collectOnly: return "debt_dir_they_owe_desc".localized
        case .repayExact: return "debt_dir_i_owe_desc".localized
        }
    }

    static func symbol(for mode: DebtMode) -> String {
        switch mode {
        case .collectOnly: return "tray.and.arrow.down"
        case .repayExact: return "arrow.uturn.left"
        }
    }
}

/// The up-front "who owes whom" choice. It replaces the buried settlement-mode
/// picker: the single most important fact of a debt is stated as a plain,
/// always-visible decision rather than hidden inside More Options.
struct CreateDebtDirectionPicker: View {
    @Binding var selection: DebtMode
    let palette: ChatPalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("debt_direction_prompt".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker("debt_direction_prompt".localized, selection: $selection) {
                // "They owe me" (collect) is listed first: it is the more common
                // intent in a debt-tracking app and reads left-to-right as the
                // money coming toward the creator.
                Text(CreateDebtDirectionCopy.optionTitle(for: .collectOnly))
                    .tag(DebtMode.collectOnly)
                Text(CreateDebtDirectionCopy.optionTitle(for: .repayExact))
                    .tag(DebtMode.repayExact)
            }
            .pickerStyle(.segmented)
            .debtSelectionFeedback(selection)

            Text(CreateDebtDirectionCopy.explanation(for: selection))
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .animation(reduceMotion ? nil : AppMotion.standard, value: selection)
        }
    }
}

struct CreateDebtModePicker: View {
    let title: String
    @Binding var selection: DebtMode
    let palette: ChatPalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker(title, selection: $selection) {
                ForEach(DebtMode.allCases, id: \.self) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .debtSelectionFeedback(selection)

            Text(CreateDebtModeCopy.explanation(for: selection))
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .animation(reduceMotion ? nil : AppMotion.standard, value: selection)
        }
    }
}

struct CreateDebtSplitPicker: View {
    let title: String
    @Binding var selection: SplitType
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Picker(title, selection: $selection) {
                ForEach(SplitType.allCases, id: \.self) { split in
                    Text(split.title).tag(split)
                }
            }
            .pickerStyle(.segmented)
            .debtSelectionFeedback(selection)
        }
    }
}

struct CreateDebtCurrencyPicker: View {
    @Binding var selection: String
    let options: [String]
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("label_currency".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            if options.count <= 3 {
                Picker("label_currency".localized, selection: $selection) {
                    ForEach(options, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.segmented)
            } else {
                Picker("label_currency".localized, selection: $selection) {
                    ForEach(options, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .debtSelectionFeedback(selection)
    }
}

struct CreateDebtFieldChrome: ViewModifier {
    let palette: ChatPalette
    let keyboard: UIKeyboardType
    let isAmount: Bool
    @Environment(\.colorScheme) private var colorScheme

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
                    .stroke(
                        isAmount ? AppColors.primary : palette.border,
                        lineWidth: AppHairline.width(for: colorScheme)
                    )
            )
            .keyboardType(keyboard)
    }
}
