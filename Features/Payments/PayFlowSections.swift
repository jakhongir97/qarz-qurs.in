import SwiftUI

struct PayFlowScreen: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let defaultDisplayCurrencyCode: String
    let availableExecutionChannels: [PayExecutionChannel]
    let currencyOptions: [String]
    let filteredTargetOptions: [PayTargetOption]
    let reviewTargetTitle: String?
    let isNothingToPayState: Bool
    let visibleErrorMessage: String?
    let isIntentStatusAutoRefreshing: Bool
    let debugSeed: PayFlowDebugSeed?
    let currentUserId: Int?
    @Binding var form: PayFlowFormState
    @ObservedObject var viewModel: PayViewModel
    let onClose: () -> Void
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void
    let onRefreshExternalIntent: () -> Void
    let onSelectTargetOption: (PayTargetOption) -> Void
    let onConfirmCashRequest: (Int) -> Void
    let onCancelCashRequest: (Int) -> Void
    let onDisputeCashRequest: (Int) -> Void
    let amountText: (Int) -> String
    let allocationLabel: (PayAllocation) -> String

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.large) {
                        PayFlowHeroCard(
                            colorScheme: colorScheme,
                            isNothingToPayState: isNothingToPayState,
                            hasFixedTarget: fixedTarget != nil
                        )

                        if form.stage == .details {
                            PayFlowDetailsStageContent(
                                colorScheme: colorScheme,
                                allowTargetSelection: allowTargetSelection,
                                fixedTarget: fixedTarget,
                                filteredTargetOptions: filteredTargetOptions,
                                currencyOptions: currencyOptions,
                                availableExecutionChannels: availableExecutionChannels,
                                isLoadingTargets: viewModel.isLoadingTargets,
                                targetLoadError: viewModel.targetLoadError,
                                debugSeed: debugSeed,
                                form: $form,
                                onSelectTargetOption: onSelectTargetOption,
                                amountText: amountText
                            )
                        } else if let preview = viewModel.preview {
                            PayFlowReviewStageContent(
                                colorScheme: colorScheme,
                                preview: preview,
                                mode: form.mode,
                                reviewTargetTitle: reviewTargetTitle,
                                executionChannelTitle: form.executionChannel.title,
                                settlementStrategyTitle: form.settlementStrategy.title,
                                payCurrencyCode: form.selectedPayCurrencyCode ?? defaultDisplayCurrencyCode,
                                sourceCurrencyCode: form.selectedSourceCurrencyCode,
                                isNothingToPayState: isNothingToPayState,
                                allocationLabel: allocationLabel
                            )
                        }

                        if let intent = viewModel.externalIntent {
                            PayFlowExternalIntentCard(
                                colorScheme: colorScheme,
                                intent: intent,
                                isAutoRefreshing: isIntentStatusAutoRefreshing,
                                isLoadingIntentStatus: viewModel.isLoadingIntentStatus,
                                onRefresh: onRefreshExternalIntent
                            )
                        }

                        if let execution = viewModel.execution {
                            PayFlowExecutionResultCard(
                                colorScheme: colorScheme,
                                execution: execution,
                                currentUserId: currentUserId,
                                isLoading: viewModel.isLoading,
                                onConfirm: onConfirmCashRequest,
                                onCancel: onCancelCashRequest,
                                onDispute: onDisputeCashRequest,
                                amountText: amountText
                            )
                        }

                        if let error = visibleErrorMessage {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(AppColors.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, AppSpacing.xLarge)
                    .padding(.top, AppSpacing.medium)
                    .padding(.bottom, 96)
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PayFlowBottomActionBar(
                    colorScheme: colorScheme,
                    stage: form.stage,
                    isLoading: viewModel.isLoading,
                    isNothingToPayState: isNothingToPayState,
                    executionChannel: form.executionChannel,
                    executeActionTitle: form.executionChannel.actionTitle,
                    onPreview: onPreview,
                    onExecute: onExecute,
                    onEditDetails: onEditDetails
                )
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }
}

private struct PayFlowExecutionResultCard: View {
    let colorScheme: ColorScheme
    let execution: PayExecutionResult
    let currentUserId: Int?
    let isLoading: Bool
    let onConfirm: (Int) -> Void
    let onCancel: (Int) -> Void
    let onDispute: (Int) -> Void
    let amountText: (Int) -> String

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let requests = execution.cashPaymentRequests ?? []

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: requests.isEmpty ? "checkmark.circle.fill" : "clock.badge.checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(requests.isEmpty ? AppColors.success : AppColors.warning)

                VStack(alignment: .leading, spacing: 3) {
                    Text(requests.isEmpty ? "Payment recorded" : "Cash confirmation pending")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(requests.isEmpty ? "The backend accepted this payment." : "The receiver must confirm before the ledger is settled.")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 8)
            }

            if !requests.isEmpty {
                VStack(spacing: AppSpacing.small) {
                    ForEach(requests) { request in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Request #\(request.id)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.primary)
                                if let status = request.status {
                                    AppStatusPill(status, systemImage: "clock", tint: palette.textSecondary)
                                }
                            }
                            Spacer()
                            if let amount = request.amount {
                                Text(amountText(amount))
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.primary)
                            }
                        }
                        .padding(AppSpacing.medium)
                        .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)

                        let actions = cashActions(for: request)
                        if !actions.isEmpty {
                            HStack(spacing: AppSpacing.small) {
                                ForEach(actions, id: \.title) { action in
                                    Button(action.title) {
                                        action.handler(request.id)
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(isLoading)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private func cashActions(for request: CashPaymentRequest) -> [CashRequestAction] {
        let normalizedStatus = request.status?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard normalizedStatus == nil || normalizedStatus == "pending" || normalizedStatus == "1" else {
            return []
        }

        let canConfirm = currentUserId == nil || request.receiverId == currentUserId || request.receiverId == nil
        let canCancel = currentUserId == nil || request.payerId == currentUserId || request.payerId == nil

        var actions: [CashRequestAction] = []
        if canConfirm {
            actions.append(CashRequestAction(title: "Confirm", handler: onConfirm))
            actions.append(CashRequestAction(title: "Dispute", handler: onDispute))
        }
        if canCancel {
            actions.append(CashRequestAction(title: "Cancel", handler: onCancel))
        }
        return actions
    }

    private struct CashRequestAction {
        let title: String
        let handler: (Int) -> Void
    }
}

private struct PayFlowDetailsStageContent: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let filteredTargetOptions: [PayTargetOption]
    let currencyOptions: [String]
    let availableExecutionChannels: [PayExecutionChannel]
    let isLoadingTargets: Bool
    let targetLoadError: String?
    let debugSeed: PayFlowDebugSeed?
    @Binding var form: PayFlowFormState
    let onSelectTargetOption: (PayTargetOption) -> Void
    let amountText: (Int) -> String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            PayFlowAmountCard(
                colorScheme: colorScheme,
                amountText: $form.amountText,
                isAmountRequired: form.isAmountRequiredForCurrentSelection,
                guidance: form.amountGuidance,
                autoFocusAmountField: debugSeed?.autoFocusAmountField == true
            )

            PayFlowModeDescriptionCard(hasFixedTarget: fixedTarget != nil)

            if allowTargetSelection && fixedTarget == nil {
                PayFlowModeCard(colorScheme: colorScheme, mode: $form.mode)
            }

            if allowTargetSelection && fixedTarget == nil && form.mode == .target {
                PayFlowTargetCard(
                    colorScheme: colorScheme,
                    targetType: $form.targetType,
                    isLoadingTargets: isLoadingTargets,
                    filteredTargetOptions: filteredTargetOptions,
                    selectedTargetOptionId: $form.selectedTargetOptionId,
                    targetLoadError: targetLoadError,
                    amountText: amountText,
                    onSelectOption: onSelectTargetOption
                )
            }

            PayFlowPreferencesCard(
                colorScheme: colorScheme,
                executionChannel: $form.executionChannel,
                settlementStrategy: $form.settlementStrategy,
                payCurrencySelection: $form.payCurrencySelection,
                sourceCurrencySelection: $form.sourceCurrencySelection,
                currencyOptions: currencyOptions,
                availableExecutionChannels: availableExecutionChannels
            )
        }
    }
}

private struct PayFlowReviewStageContent: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let mode: PayMode
    let reviewTargetTitle: String?
    let executionChannelTitle: String
    let settlementStrategyTitle: String
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let isNothingToPayState: Bool
    let allocationLabel: (PayAllocation) -> String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            PayFlowReviewSummaryCard(
                colorScheme: colorScheme,
                modeTitle: mode == .all ? "mode_all".localized : "mode_target".localized,
                targetTitle: reviewTargetTitle,
                executionChannelTitle: executionChannelTitle,
                settlementStrategyTitle: settlementStrategyTitle,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )

            if isNothingToPayState {
                PayFlowNothingToPayCard(colorScheme: colorScheme)
            }

            PayFlowPreviewCard(
                colorScheme: colorScheme,
                preview: preview,
                allocationLabel: allocationLabel
            )
        }
    }
}

private struct PayFlowModeDescriptionCard: View {
    let hasFixedTarget: Bool

    var body: some View {
        Text(hasFixedTarget
             ? "desc_target_payment".localized
             : "desc_auto_allocate".localized)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
    }
}

private struct PayFlowNothingToPayCard: View {
    let colorScheme: ColorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: AppSpacing.medium) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppColors.success)
            VStack(alignment: .leading, spacing: 3) {
                Text("payment_already_paid_title".localized)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("payment_already_paid_subtitle".localized)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 8)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
    }
}
