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
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)

                if showCurrency {
                    CreateDebtCurrencyBadge(currencyCode: currencyCode, palette: palette)
                }
            }

            if isTitleField {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
                    .modifier(
                        CreateDebtFieldChrome(
                            palette: palette,
                            keyboard: keyboard
                        )
                    )
                    .focused(focusedField, equals: .title)
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
                    .modifier(
                        CreateDebtFieldChrome(
                            palette: palette,
                            keyboard: keyboard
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
                .font(.system(size: 12, weight: .semibold))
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
                .font(.system(size: 12, weight: .semibold))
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
                .font(.system(size: 12, weight: .semibold))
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
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
    }
}

struct CreateDebtFieldChrome: ViewModifier {
    let palette: ChatPalette
    let keyboard: UIKeyboardType

    func body(content: Content) -> some View {
        content
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
            .keyboardType(keyboard)
    }
}
