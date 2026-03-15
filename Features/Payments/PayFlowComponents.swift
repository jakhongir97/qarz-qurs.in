import PassKit
import SwiftUI

struct PayFlowHeroCard: View {
    let colorScheme: ColorScheme
    let isNothingToPayState: Bool
    let hasFixedTarget: Bool

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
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
                    Text(hasFixedTarget
                         ? "desc_pay_mode_target".localized
                         : "desc_pay_mode_all".localized)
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

        return VStack(alignment: .leading, spacing: 8) {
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

        return VStack(alignment: .leading, spacing: 12) {
            Text("section_preferences".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            HStack {
                Text("payment_channel".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Picker("payment_channel".localized, selection: $executionChannel) {
                    ForEach(availableExecutionChannels) { channel in
                        Text(channel.title).tag(channel)
                    }
                }
                .pickerStyle(.menu)
            }

            Divider().overlay(palette.border)

            HStack {
                Text("label_settlement_strategy".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Picker("label_settlement_strategy".localized, selection: $settlementStrategy) {
                    ForEach(SettlementStrategy.allCases) { strategy in
                        Text(strategy.title).tag(strategy)
                    }
                }
                .pickerStyle(.menu)
            }

            Divider().overlay(palette.border)

            HStack {
                Text("label_pay_currency".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Picker("label_pay_currency".localized, selection: $payCurrencySelection) {
                    Text("option_default_currency".localized).tag("DEFAULT")
                    ForEach(currencyOptions, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
            }

            Divider().overlay(palette.border)

            HStack {
                Text("source_currency_optional".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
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

        return VStack(alignment: .leading, spacing: 10) {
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

        return VStack(alignment: .leading, spacing: 12) {
            Text("label_target".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            Picker("label_type".localized, selection: $targetType) {
                Text("type_debt".localized).tag(ObligationSourceType.debt)
                Text("type_expense".localized).tag(ObligationSourceType.expense)
                Text("type_bundle".localized).tag(ObligationSourceType.expenseBundle)
            }
            .pickerStyle(.segmented)
            .padding(4)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 14))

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
                        targetOptionButton(option: option, palette: palette)
                    }
                }
            }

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

    private func targetOptionButton(option: PayTargetOption, palette: ChatPalette) -> some View {
        Button {
            selectedTargetOptionId = option.id
            onSelectOption(option)
        } label: {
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
                    Text(amountText(option.remainingAmount))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.primary)

                    Image(systemName: option.id == selectedTargetOptionId ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(option.id == selectedTargetOptionId ? AppColors.primary : palette.textSecondary)
                }
            }
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        option.id == selectedTargetOptionId ? AppColors.primary : palette.border,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct PayFlowPreviewCard: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let allocationLabel: (PayAllocation) -> String

    private var displayCurrencyCode: String {
        MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
            ?? "UZS"
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            Text("title_preview".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            VStack(spacing: 10) {
                ForEach(preview.allocations) { allocation in
                    HStack {
                        Text(allocationLabel(allocation))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)

                        Spacer()

                        Text(formatCurrency(allocation.allocateAmount, code: displayCurrencyCode))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                    .padding(14)
                    .background(palette.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.border, lineWidth: 1)
                    )
                }
            }

            summaryRow(
                title: "label_allocated".localized,
                value: formatCurrency(preview.totalAllocated, code: displayCurrencyCode),
                palette: palette
            )

            summaryRow(
                title: "label_left".localized,
                value: formatCurrency(preview.amountLeft, code: displayCurrencyCode),
                palette: palette
            )

            if let source = preview.sourceCurrencyCode, !source.isEmpty {
                summaryRow(
                    title: "label_source_currency".localized,
                    value: MoneyCodec.normalizedCurrencyCode(source) ?? source,
                    palette: palette
                )
            }

            if let pay = preview.payCurrencyCode, !pay.isEmpty {
                summaryRow(
                    title: "label_pay_currency".localized,
                    value: MoneyCodec.normalizedCurrencyCode(pay) ?? pay,
                    palette: palette
                )
            }

            if let fxRate = preview.fxRate, !fxRate.isEmpty {
                summaryRow(
                    title: "label_fx_rate".localized,
                    value: fxRate,
                    palette: palette
                )
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private func summaryRow(title: String, value: String, palette: ChatPalette) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
        }
    }

    private func formatCurrency(_ amount: Int, code: String) -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }
}

struct PayFlowReviewSummaryCard: View {
    let colorScheme: ColorScheme
    let modeTitle: String
    let targetTitle: String?
    let executionChannelTitle: String
    let settlementStrategyTitle: String
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            Text("title_review".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            summaryRow(title: "label_mode".localized, value: modeTitle, palette: palette)

            if let targetTitle {
                summaryRow(title: "label_target".localized, value: targetTitle, palette: palette)
            }

            summaryRow(title: "payment_channel".localized, value: executionChannelTitle, palette: palette)
            summaryRow(title: "label_settlement_strategy".localized, value: settlementStrategyTitle, palette: palette)

            if let payCurrencyCode {
                summaryRow(title: "label_pay_currency".localized, value: payCurrencyCode, palette: palette)
            }

            if let sourceCurrencyCode {
                summaryRow(title: "label_source_currency".localized, value: sourceCurrencyCode, palette: palette)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private func summaryRow(title: String, value: String, palette: ChatPalette) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            Spacer(minLength: 8)

            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct PayFlowBottomActionBar: View {
    let colorScheme: ColorScheme
    let stage: PayFlowStage
    let isLoading: Bool
    let isNothingToPayState: Bool
    let executionChannel: PayExecutionChannel
    let executeActionTitle: String
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return Group {
            if stage == .details {
                Button(action: onPreview) {
                    HStack(spacing: 8) {
                        if isLoading {
                            ProgressView()
                                .tint(AppColors.background)
                        }
                        Text("button_review_payment".localized)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppColors.background)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppColors.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(isLoading)
            } else {
                HStack(spacing: 12) {
                    Button(action: onEditDetails) {
                        HStack(spacing: 8) {
                            Text("button_edit_details".localized)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(palette.border, lineWidth: 1)
                        )
                    }

                    if executionChannel == .applePayIntent && !isNothingToPayState {
                        ZStack {
                            ApplePayCallToActionButton(
                                colorScheme: colorScheme,
                                isEnabled: !isLoading
                            ) {
                                onExecute()
                            }
                            if isLoading {
                                ProgressView()
                                    .tint(colorScheme == .dark ? .black : .white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                    } else {
                        Button(action: onExecute) {
                            HStack(spacing: 8) {
                                if isLoading {
                                    ProgressView()
                                        .tint(AppColors.background)
                                }
                                Text(isNothingToPayState ? "all_settled".localized : executeActionTitle)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(AppColors.background)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                AppColors.primary
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .disabled(isLoading || isNothingToPayState)
                        .opacity(isNothingToPayState ? 0.6 : 1)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(
            palette.background
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(palette.border.opacity(0.9))
                        .frame(height: 1)
                }
        )
    }
}

private struct ApplePayCallToActionButton: UIViewRepresentable {
    let colorScheme: ColorScheme
    let isEnabled: Bool
    let action: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    func makeUIView(context: Context) -> PKPaymentButton {
        let button = PKPaymentButton(
            paymentButtonType: .buy,
            paymentButtonStyle: buttonStyle
        )
        button.layer.cornerRadius = 16
        button.layer.masksToBounds = true
        button.addTarget(context.coordinator, action: #selector(Coordinator.didTap), for: .touchUpInside)
        return button
    }

    func updateUIView(_ uiView: PKPaymentButton, context: Context) {
        context.coordinator.action = action
        uiView.isEnabled = isEnabled
        uiView.alpha = isEnabled ? 1 : 0.6
    }

    private var buttonStyle: PKPaymentButtonStyle {
        colorScheme == .dark ? .white : .black
    }

    final class Coordinator: NSObject {
        var action: () -> Void

        init(action: @escaping () -> Void) {
            self.action = action
        }

        @objc func didTap() {
            action()
        }
    }
}

struct PayFlowExternalIntentCard: View {
    let colorScheme: ColorScheme
    let intent: ExternalPaymentIntent
    let isAutoRefreshing: Bool
    let isLoadingIntentStatus: Bool
    let onRefresh: () -> Void

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return VStack(alignment: .leading, spacing: 12) {
            Text("section_external_intent".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)

            keyValueRow(title: "label_id".localized, value: intent.id, palette: palette)

            if let method = intent.method?.title {
                keyValueRow(title: "label_method".localized, value: method, palette: palette)
            }

            if let status = intent.status, !status.isEmpty {
                keyValueRow(title: "label_status".localized, value: status.uppercased(), palette: palette)
            }

            if let actionType = intent.nextAction?.type, !actionType.isEmpty {
                keyValueRow(title: "label_next_action".localized, value: actionType, palette: palette)
            }

            if let urlString = intent.nextAction?.resolvedURLString,
               let url = URL(string: urlString) {
                Link(destination: url) {
                    Text("button_open_payment_link".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppColors.primary)
                }
            }

            if isAutoRefreshing && !isLoadingIntentStatus {
                Text("pay_external_intent_autorefreshing".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Button(action: onRefresh) {
                HStack(spacing: 8) {
                    if isLoadingIntentStatus {
                        ProgressView()
                            .tint(.primary)
                    }
                    Text("button_refresh_intent_status".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isLoadingIntentStatus)
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private func keyValueRow(title: String, value: String, palette: ChatPalette) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
        }
    }
}
