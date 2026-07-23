import SwiftUI
import UIKit

struct CreateDebtDraftField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let currencyCode: String
    let palette: ChatPalette
    var keyboard: UIKeyboardType = .default
    var showCurrency: Bool = false
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    var isTitleField: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(title.replacingOccurrences(of: "UZS", with: currencyCode))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                if showCurrency {
                    CreateDebtCurrencyBadge(currencyCode: currencyCode, palette: palette)
                }
            }

            if isTitleField {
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
                    .focused(focusedField, equals: .title)
            } else {
                TextField(
                    "",
                    text: $text,
                    prompt: Text(placeholder).foregroundColor(
                        showCurrency ? AppColors.onPrimary.opacity(0.62) : palette.textSecondary
                    )
                )
                    .modifier(
                        CreateDebtFieldChrome(
                            palette: palette,
                            keyboard: keyboard,
                            isAmount: showCurrency
                        )
                    )
            }
        }
    }
}

struct CreateDebtModePicker: View {
    let title: String
    @Binding var selection: DebtMode
    let palette: ChatPalette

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
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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

            Group {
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
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

struct CreateDebtCurrencyBadge: View {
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

struct CreateDebtFieldChrome: ViewModifier {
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
