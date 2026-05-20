import PassKit
import SwiftUI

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

    private var presentation: PayFlowBottomBarPresentation {
        PayFlowComponentSupport.bottomBarPresentation(
            stage: stage,
            isLoading: isLoading,
            isNothingToPayState: isNothingToPayState,
            executionChannel: executionChannel,
            executeActionTitle: executeActionTitle
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Group {
            if presentation.showsEditDetails {
                HStack(spacing: AppSpacing.medium) {
                    editDetailsButton(palette: palette)
                    primaryActionView
                }
            } else {
                primaryActionView
            }
        }
        .padding(.horizontal, AppSpacing.xLarge)
        .padding(.vertical, AppSpacing.small)
        .background(
            palette.background
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(palette.border.opacity(0.9))
                        .frame(height: 1)
                }
        )
    }

    @ViewBuilder
    private var primaryActionView: some View {
        switch presentation.primaryAction {
        case .review(let title, let isDisabled):
            Button(action: onPreview) {
                HStack(spacing: AppSpacing.small) {
                    if presentation.isLoading {
                        ProgressView()
                            .tint(AppColors.background)
                    }
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppColors.background)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .disabled(isDisabled)
        case .applePay(let isEnabled):
            ZStack {
                ApplePayCallToActionButton(
                    colorScheme: colorScheme,
                    isEnabled: isEnabled
                ) {
                    onExecute()
                }
                if presentation.isLoading {
                    ProgressView()
                        .tint(colorScheme == .dark ? .black : .white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
        case .execute(let title, let isDisabled, let isDimmed):
            Button(action: onExecute) {
                HStack(spacing: AppSpacing.small) {
                    if presentation.isLoading {
                        ProgressView()
                            .tint(AppColors.background)
                    }
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppColors.background)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .disabled(isDisabled)
            .opacity(isDimmed ? 0.6 : 1)
        }
    }

    private func editDetailsButton(palette: ChatPalette) -> some View {
        Button(action: onEditDetails) {
            HStack(spacing: AppSpacing.small) {
                Text("button_edit_details".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
        }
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
        button.layer.cornerRadius = AppRadius.medium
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

    private var presentation: PayFlowExternalIntentPresentation {
        PayFlowComponentSupport.externalIntentPresentation(
            intent: intent,
            isAutoRefreshing: isAutoRefreshing,
            isLoadingIntentStatus: isLoadingIntentStatus
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("section_external_intent".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            ForEach(presentation.detailRows) { row in
                PayFlowSummaryRowView(row: row, palette: palette)
            }

            if let urlString = presentation.actionURLString,
               let url = URL(string: urlString) {
                Link(destination: url) {
                    Text("button_open_payment_link".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppColors.primary)
                }
            }

            if presentation.showsAutoRefreshNotice {
                Text("pay_external_intent_autorefreshing".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Button(action: onRefresh) {
                HStack(spacing: AppSpacing.small) {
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
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isLoadingIntentStatus)
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
