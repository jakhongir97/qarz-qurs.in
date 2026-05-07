import SwiftUI

struct PayFlowHeroCard: View {
    let colorScheme: ColorScheme
    let isNothingToPayState: Bool
    let hasFixedTarget: Bool

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(palette.surfaceAlt)
                        .frame(width: 42, height: 42)
                        .overlay(
                            Circle()
                                .stroke(palette.border, lineWidth: 1)
                        )
                    Image(systemName: isNothingToPayState ? "checkmark.seal.fill" : "arrow.up.right.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("title_send_payment".localized)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text(hasFixedTarget ? "desc_pay_mode_target".localized : "desc_pay_mode_all".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if isNothingToPayState {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppColors.success)
                    Text("payment_already_paid_subtitle".localized)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }
}

struct PayFlowAmountCard: View {
    let colorScheme: ColorScheme
    @Binding var amountText: String
    let isAmountRequired: Bool
    let guidance: String?
    let autoFocusAmountField: Bool

    @FocusState private var isAmountFieldFocused: Bool

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 8) {
            Text(isAmountRequired ? "label_amount".localized : "label_amount_optional".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            TextField("0", text: $amountText)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .padding(16)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .keyboardType(.decimalPad)
                .focused($isAmountFieldFocused)

            if let guidance {
                Text(guidance)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
        .onAppear {
            guard autoFocusAmountField else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                isAmountFieldFocused = true
            }
        }
    }
}

struct PayFlowPreferencesCard: View {
    let colorScheme: ColorScheme
    @Binding var executionChannel: PayExecutionChannel
    @Binding var settlementStrategy: SettlementStrategy
    @Binding var payCurrencySelection: String
    @Binding var sourceCurrencySelection: String
    let currencyOptions: [String]
    let availableExecutionChannels: [PayExecutionChannel]

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            Text("section_preferences".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: "payment_channel".localized
            ) {
                Picker("payment_channel".localized, selection: $executionChannel) {
                    ForEach(availableExecutionChannels) { channel in
                        Text(channel.title).tag(channel)
                    }
                }
                .pickerStyle(.menu)
            }

            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: "label_settlement_strategy".localized
            ) {
                Picker("label_settlement_strategy".localized, selection: $settlementStrategy) {
                    ForEach(SettlementStrategy.allCases) { strategy in
                        Text(strategy.title).tag(strategy)
                    }
                }
                .pickerStyle(.menu)
            }

            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: "label_pay_currency".localized
            ) {
                Picker("label_pay_currency".localized, selection: $payCurrencySelection) {
                    Text("option_default_currency".localized).tag("DEFAULT")
                    ForEach(currencyOptions, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
            }

            PayFlowMenuPreferenceRow(
                colorScheme: colorScheme,
                title: "source_currency_optional".localized
            ) {
                Picker("source_currency_optional".localized, selection: $sourceCurrencySelection) {
                    Text("option_auto".localized).tag("AUTO")
                    ForEach(currencyOptions, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}

struct PayFlowModeCard: View {
    let colorScheme: ColorScheme
    @Binding var mode: PayMode

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text("label_pay_mode".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_mode".localized, selection: $mode) {
                Text("mode_all".localized).tag(PayMode.all)
                Text("mode_target".localized).tag(PayMode.target)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}

struct PayFlowTargetCard: View {
    let colorScheme: ColorScheme
    @Binding var targetType: ObligationSourceType
    let isLoadingTargets: Bool
    let filteredTargetOptions: [PayTargetOption]
    @Binding var selectedTargetOptionId: String?
    let targetLoadError: String?
    let amountText: (Int) -> String
    let onSelectOption: (PayTargetOption) -> Void

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            Text("label_target".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_type".localized, selection: $targetType) {
                Text("type_debt".localized).tag(ObligationSourceType.debt)
                Text("type_expense".localized).tag(ObligationSourceType.expense)
                Text("type_bundle".localized).tag(ObligationSourceType.expenseBundle)
                Text("Consolidation").tag(ObligationSourceType.consolidation)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            PayFlowTargetContent(
                palette: palette,
                isLoadingTargets: isLoadingTargets,
                filteredTargetOptions: filteredTargetOptions,
                selectedTargetOptionId: $selectedTargetOptionId,
                amountText: amountText,
                onSelectOption: onSelectOption
            )

            if let targetLoadError,
               !targetLoadError.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(targetLoadError)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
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
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                content
            }

            Divider()
                .overlay(palette.border)
        }
    }
}

private struct PayFlowTargetContent: View {
    let palette: ChatPalette
    let isLoadingTargets: Bool
    let filteredTargetOptions: [PayTargetOption]
    @Binding var selectedTargetOptionId: String?
    let amountText: (Int) -> String
    let onSelectOption: (PayTargetOption) -> Void

    var body: some View {
        if isLoadingTargets {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.primary)
                Text("loading_pay".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else if filteredTargetOptions.isEmpty {
            Text("no_pay_items".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            VStack(spacing: 10) {
                ForEach(filteredTargetOptions) { option in
                    PayFlowTargetOptionButton(
                        option: option,
                        palette: palette,
                        isSelected: option.id == selectedTargetOptionId,
                        amountText: amountText(option.remainingAmount)
                    ) {
                        selectedTargetOptionId = option.id
                        onSelectOption(option)
                    }
                }
            }
        }
    }
}

private struct PayFlowTargetOptionButton: View {
    let option: PayTargetOption
    let palette: ChatPalette
    let isSelected: Bool
    let amountText: String
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let subtitle = option.subtitle {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(amountText)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.primary)

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? AppColors.primary : palette.textSecondary)
                }
            }
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? AppColors.primary : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
