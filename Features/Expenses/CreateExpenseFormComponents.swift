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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(title.replacingOccurrences(of: "UZS", with: currencyCode))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                if showCurrency {
                    CreateExpenseCurrencyBadge(currencyCode: currencyCode, palette: palette)
                }
            }

            if isTitleField {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
                    .modifier(
                        CreateExpenseFieldChrome(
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
                        CreateExpenseFieldChrome(
                            palette: palette,
                            keyboard: keyboard,
                            isAmount: showCurrency
                        )
                    )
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
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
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
