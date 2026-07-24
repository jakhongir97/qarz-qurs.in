import SwiftUI

struct PayFlowScreen: View {
    let colorScheme: ColorScheme
    let allowTargetSelection: Bool
    let fixedTarget: PayTarget?
    let fixedTargetOption: PayTargetOption?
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
                                fixedTargetOption: fixedTargetOption,
                                displayCurrencyCode: defaultDisplayCurrencyCode,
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
                                counterpartyName: fixedTargetOption?.counterpartyName,
                                isLoading: viewModel.isLoading,
                                onConfirm: onConfirmCashRequest,
                                onCancel: onCancelCashRequest,
                                onDispute: onDisputeCashRequest,
                                fallbackCurrencyCode: defaultDisplayCurrencyCode
                            )
                        }

                        if let error = visibleErrorMessage {
                            PayFlowInlineErrorCard(colorScheme: colorScheme, message: error)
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
                } else {
                    // Terminal states keep the bottom slot alive: an explicit
                    // Done instead of an empty half-screen dead end.
                    PayFlowDoneBar(
                        colorScheme: colorScheme,
                        isLoading: viewModel.isLoading,
                        onDone: onClose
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
        // Money mid-flight must not be swiped away: block interactive dismiss
        // while executing and while a two-sided cash confirmation is pending,
        // matching the create-form convention. The explicit Close/Done
        // buttons remain the way out.
        .interactiveDismissDisabled(
            viewModel.isLoading || (viewModel.execution?.cashPaymentRequests?.isEmpty == false)
        )
    }
}

/// Errors share the designed-card grammar (icon on a real surface, aligned to
/// the content column) instead of a naked red line floating on the
/// background. Red stays reserved for the icon; the message reads in primary.
private struct PayFlowInlineErrorCard: View {
    let colorScheme: ColorScheme
    let message: String

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColors.error)
                .accessibilityHidden(true)

            Text(message)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
    }
}

private struct PayFlowExecutionResultCard: View {
    let colorScheme: ColorScheme
    let execution: PayExecutionResult
    let currentUserId: Int?
    let counterpartyName: String?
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
                    .font(.headline.weight(.bold))
                    .foregroundStyle(requests.isEmpty ? AppColors.success : AppColors.warning)

                VStack(alignment: .leading, spacing: 3) {
                    Text(requests.isEmpty ? "pay_recorded".localized : "pay_cash_confirmation_pending".localized)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(requests.isEmpty ? "pay_recorded_desc".localized : "pay_cash_confirmation_desc".localized)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)
            }

            if !requests.isEmpty {
                VStack(spacing: AppSpacing.small) {
                    ForEach(requests) { request in
                        pendingCashRequestRow(request, palette: palette)

                        let actions = CashPaymentRequestActionSupport.availableActions(
                            for: request,
                            currentUserId: currentUserId
                        )
                        if !actions.isEmpty {
                            CashActionButtons(
                                actions: actions,
                                isDisabled: isLoading
                            ) { action in
                                pendingCashAction = action
                                pendingCashRequestID = request.id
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
            Text(confirmationMessageText)
        }
    }

    private func pendingCashRequestRow(_ request: CashPaymentRequest, palette: ChatPalette) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("type_cash_payment".localized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)

                    if let dateLabel = DateParser.shortDateLabel(from: request.createdAt) {
                        Text(dateLabel)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }

                    if let status = request.status {
                        AppStatusPill(status, systemImage: "clock", tint: palette.textSecondary)
                    }
                }
                Spacer()
                if let amountText = PayFlowComponentSupport.cashRequestAmountText(
                    request,
                    fallbackCurrencyCode: fallbackCurrencyCode
                ) {
                    // The money awaiting two-sided confirmation is the point
                    // of this card; it must not collapse to caption size.
                    Text(amountText)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            if let counterpartyName, request.payerId == currentUserId {
                Text(String(format: "pay_cash_request_waiting_for".localized, counterpartyName))
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)
    }

    private var confirmationMessageText: String {
        guard let action = pendingCashAction else { return "" }
        let request = (execution.cashPaymentRequests ?? [])
            .first { $0.id == pendingCashRequestID }
        let amountText = request.flatMap {
            PayFlowComponentSupport.cashRequestAmountText($0, fallbackCurrencyCode: fallbackCurrencyCode)
        }
        return action.confirmationMessage(amountText: amountText)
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
    let fixedTargetOption: PayTargetOption?
    let displayCurrencyCode: String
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
            // Quick-pay flows arrive with the target pre-chosen; name who and
            // what is being paid before asking for a number.
            if fixedTarget != nil, let fixedTargetOption {
                PayFlowFixedTargetContextCard(
                    colorScheme: colorScheme,
                    option: fixedTargetOption,
                    amountText: amountText
                )
            }

            PayFlowAmountCard(
                colorScheme: colorScheme,
                amountText: $form.amountText,
                isAmountRequired: form.isAmountRequiredForCurrentSelection,
                guidance: form.amountGuidance,
                currencyCode: displayCurrencyCode,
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
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColors.success)
            VStack(alignment: .leading, spacing: 3) {
                Text("payment_already_paid_title".localized)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("payment_already_paid_subtitle".localized)
                    .font(.caption.weight(.regular))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 8)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
    }
}
