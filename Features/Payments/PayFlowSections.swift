import SwiftUI

struct PayFlowScreen: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let defaultDisplayCurrencyCode: String
    let currencyOptions: [String]
    let filteredTargetOptions: [PayTargetOption]
    let reviewTargetTitle: String?
    let isNothingToPayState: Bool
    let visibleErrorMessage: String?
    let debugSeed: PayFlowDebugSeed?
    let currentUserId: Int?
    @Binding var form: PayFlowFormState
    @ObservedObject var viewModel: PayViewModel
    let onClose: () -> Void
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void
    let onSelectTargetOption: (PayTargetOption) -> Void
    let onConfirmCashRequest: (Int) -> Void
    let onCancelCashRequest: (Int) -> Void
    let onDisputeCashRequest: (Int) -> Void
    let amountText: (Int, String) -> String
    let allocationLabel: (PayAllocation) -> String

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.xLarge) {
                        if form.stage == .details {
                            PayFlowDetailsStageContent(
                                colorScheme: colorScheme,
                                allowTargetSelection: allowTargetSelection,
                                fixedTarget: fixedTarget,
                                filteredTargetOptions: filteredTargetOptions,
                                currencyOptions: currencyOptions,
                                isLoadingTargets: viewModel.isLoadingTargets,
                                targetLoadError: viewModel.targetLoadError,
                                debugSeed: debugSeed,
                                form: $form,
                                onSelectTargetOption: onSelectTargetOption,
                                amountText: amountText
                            )
                        } else if let reviewedSnapshot = viewModel.reviewedSnapshot {
                            PayFlowReviewStageContent(
                                colorScheme: colorScheme,
                                preview: reviewedSnapshot.preview,
                                mode: reviewedSnapshot.input.mode,
                                reviewTargetTitle: reviewTargetTitle,
                                isNothingToPayState: isNothingToPayState,
                                allocationLabel: allocationLabel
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
                                fallbackCurrencyCode: defaultDisplayCurrencyCode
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
                    .padding(.top, AppSpacing.large)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
            }
            .navigationTitle("title_send_payment".localized)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if viewModel.execution == nil {
                    PayFlowBottomActionBar(
                        colorScheme: colorScheme,
                        stage: form.stage,
                        isLoading: viewModel.isLoading,
                        isNothingToPayState: isNothingToPayState,
                        onPreview: onPreview,
                        onExecute: onExecute,
                        onEditDetails: onEditDetails
                    )
                }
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
    let fallbackCurrencyCode: String
    @State private var pendingCashAction: CashPaymentRequestUserAction?
    @State private var pendingCashRequestID: Int?

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let requests = execution.cashPaymentRequests ?? []

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: requests.isEmpty ? "checkmark.circle.fill" : "clock.badge.checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(requests.isEmpty ? AppColors.success : AppColors.warning)

                VStack(alignment: .leading, spacing: 3) {
                    Text(requests.isEmpty ? "pay_recorded".localized : "pay_cash_confirmation_pending".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(requests.isEmpty ? "pay_recorded_desc".localized : "pay_cash_confirmation_desc".localized)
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
                                Text("type_cash_payment".localized)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.primary)
                                if let status = request.status {
                                    AppStatusPill(status, systemImage: "clock", tint: palette.textSecondary)
                                }
                            }
                            Spacer()
                            if let amountText = PayFlowComponentSupport.cashRequestAmountText(
                                request,
                                fallbackCurrencyCode: fallbackCurrencyCode
                            ) {
                                Text(amountText)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.primary)
                            }
                        }
                        .padding(AppSpacing.medium)
                        .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)

                        let actions = CashPaymentRequestActionSupport.availableActions(
                            for: request,
                            currentUserId: currentUserId
                        )
                        if !actions.isEmpty {
                            HStack(spacing: AppSpacing.small) {
                                ForEach(actions) { action in
                                    Button(action.title) {
                                        pendingCashAction = action
                                        pendingCashRequestID = request.id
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
        .confirmationDialog(
            pendingCashAction?.confirmationTitle ?? "",
            isPresented: cashActionConfirmationPresented,
            titleVisibility: .visible
        ) {
            if let action = pendingCashAction {
                if action == .confirm {
                    Button(action.title) { performConfirmedCashAction(action) }
                } else {
                    Button(action.title, role: .destructive) { performConfirmedCashAction(action) }
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text(pendingCashAction?.confirmationMessage ?? "")
        }
    }

    private var cashActionConfirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingCashAction != nil && pendingCashRequestID != nil },
            set: { isPresented in
                if !isPresented {
                    pendingCashAction = nil
                    pendingCashRequestID = nil
                }
            }
        )
    }

    private func performConfirmedCashAction(_ action: CashPaymentRequestUserAction) {
        guard let requestID = pendingCashRequestID else { return }
        pendingCashAction = nil
        pendingCashRequestID = nil
        perform(action, requestID: requestID)
    }

    private func perform(_ action: CashPaymentRequestUserAction, requestID: Int) {
        switch action {
        case .confirm:
            onConfirm(requestID)
        case .dispute:
            onDispute(requestID)
        case .cancel:
            onCancel(requestID)
        }
    }
}

private struct PayFlowDetailsStageContent: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let filteredTargetOptions: [PayTargetOption]
    let currencyOptions: [String]
    let isLoadingTargets: Bool
    let targetLoadError: String?
    let debugSeed: PayFlowDebugSeed?
    @Binding var form: PayFlowFormState
    let onSelectTargetOption: (PayTargetOption) -> Void
    let amountText: (Int, String) -> String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            PayFlowAmountCard(
                colorScheme: colorScheme,
                amountText: $form.amountText,
                isAmountRequired: form.isAmountRequiredForCurrentSelection,
                guidance: form.amountGuidance,
                autoFocusAmountField: debugSeed?.autoFocusAmountField == true
            )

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
                payCurrencySelection: $form.payCurrencySelection,
                sourceCurrencySelection: $form.sourceCurrencySelection,
                currencyOptions: currencyOptions,
                isSourceCurrencyLocked: fixedTarget != nil
            )
        }
    }
}

private struct PayFlowReviewStageContent: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let mode: PayMode
    let reviewTargetTitle: String?
    let isNothingToPayState: Bool
    let allocationLabel: (PayAllocation) -> String

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            PayFlowPreviewCard(
                colorScheme: colorScheme,
                preview: preview,
                reviewTitle: reviewTargetTitle ?? (mode == .all ? "title_send_payment".localized : nil),
                allocationLabel: allocationLabel
            )

            if isNothingToPayState {
                PayFlowNothingToPayCard(colorScheme: colorScheme)
            }
        }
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
