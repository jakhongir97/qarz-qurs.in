import SwiftUI

struct PayFlowHeroCard: View {
    let colorScheme: ColorScheme
    let isNothingToPayState: Bool
    let hasFixedTarget: Bool

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.medium) {
                ZStack {
                    Circle()
                        .fill(palette.surfaceAlt)
                        .frame(width: AppIconSize.control, height: AppIconSize.control)
                        .overlay(
                            Circle()
                                .stroke(palette.border, lineWidth: 1)
                        )
                    Image(systemName: isNothingToPayState ? "checkmark.seal.fill" : "arrow.up.right.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("title_send_payment".localized)
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text(hasFixedTarget ? "desc_pay_mode_target".localized : "desc_pay_mode_all".localized)
                        .font(.system(size: 12, weight: .regular))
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
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(isAmountRequired ? "label_amount".localized : "label_amount_optional".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            TextField("0", text: $amountText)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .padding(AppSpacing.large)
                .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
                .keyboardType(.decimalPad)
                .focused($isAmountFieldFocused)

            if let guidance {
                Text(guidance)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("section_preferences".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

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
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Picker("label_mode".localized, selection: $mode) {
                Text("mode_all".localized).tag(PayMode.all)
                Text("mode_target".localized).tag(PayMode.target)
            }
            .pickerStyle(.segmented)
            .padding(3)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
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
    let amountText: (Int) -> String
    let onSelectOption: (PayTargetOption) -> Void

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("label_target".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Picker("label_type".localized, selection: $targetType) {
                Text("type_debt".localized).tag(ObligationSourceType.debt)
                Text("type_expense".localized).tag(ObligationSourceType.expense)
                Text("type_bundle".localized).tag(ObligationSourceType.expenseBundle)
                Text("Consolidation").tag(ObligationSourceType.consolidation)
            }
            .pickerStyle(.segmented)
            .padding(3)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))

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
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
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
            .padding(AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)
        } else if filteredTargetOptions.isEmpty {
            Text("no_pay_items".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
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
            .padding(AppSpacing.medium)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(isSelected ? AppColors.primary.opacity(0.08) : palette.surfaceAlt)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(isSelected ? AppColors.primary : palette.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
