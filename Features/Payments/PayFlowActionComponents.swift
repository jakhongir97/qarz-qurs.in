import SwiftUI

/// The one blessed treatment for the trust-critical cash confirm/decline
/// pair, wherever it appears (pay result card, activity inbox, pair chat):
/// 44pt capsules, confirm filled with the product tint, everything else a
/// quiet neutral. `usesInverseStyle` serves inverse hero surfaces.
struct CashActionButtons: View {
    let actions: [CashPaymentRequestUserAction]
    var usesInverseStyle = false
    var isDisabled = false
    let onSelect: (CashPaymentRequestUserAction) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.small) {
                buttons(expand: false)
            }

            VStack(spacing: AppSpacing.small) {
                buttons(expand: true)
            }
        }
    }

    @ViewBuilder
    private func buttons(expand: Bool) -> some View {
        ForEach(actions) { action in
            Button {
                onSelect(action)
            } label: {
                Text(action.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(foreground(for: action))
                    .frame(maxWidth: expand ? .infinity : nil)
                    .frame(minHeight: 44)
                    .padding(.horizontal, AppSpacing.large)
                    .background(background(for: action))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
        }
    }

    private func foreground(for action: CashPaymentRequestUserAction) -> Color {
        if action == .confirm {
            return usesInverseStyle ? AppColors.primary : AppColors.onPrimary
        }
        return usesInverseStyle ? AppColors.onPrimary : AppColors.textPrimary
    }

    private func background(for action: CashPaymentRequestUserAction) -> Color {
        if action == .confirm {
            return usesInverseStyle ? AppColors.onPrimary : AppColors.primary
        }
        return usesInverseStyle
            ? AppColors.onPrimary.opacity(0.14)
            : AppColors.secondaryBackground
    }
}

/// Terminal payment states must not dead-end: after the result card lands,
/// the fixed bottom slot offers one explicit way forward.
struct PayFlowDoneBar: View {
    let colorScheme: ColorScheme
    var isLoading = false
    let onDone: () -> Void

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 0) {
            Button(action: onDone) {
                Text("button_done".localized)
                    .font(.headline)
                    .multilineTextAlignment(.center)
            }
            .buttonStyle(.appPrimary())
            .disabled(isLoading)
        }
        .padding(.horizontal, AppSpacing.xLarge)
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.xSmall)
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

struct PayFlowBottomActionBar: View {
    let colorScheme: ColorScheme
    let stage: PayFlowStage
    let isLoading: Bool
    let isNothingToPayState: Bool
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void

    private var presentation: PayFlowBottomBarPresentation {
        PayFlowComponentSupport.bottomBarPresentation(
            stage: stage,
            isLoading: isLoading,
            isNothingToPayState: isNothingToPayState
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xSmall) {
            primaryActionView

            if presentation.showsEditDetails {
                editDetailsButton(palette: palette)
            }
        }
        .padding(.horizontal, AppSpacing.xLarge)
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.xSmall)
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
                    }
                    Text(title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(.appPrimary(isLoading: presentation.isLoading))
            .disabled(isDisabled)
        case .execute(let title, let isDisabled, _):
            Button(action: onExecute) {
                HStack(spacing: AppSpacing.small) {
                    if presentation.isLoading {
                        ProgressView()
                    }
                    Text(title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(.appPrimary(isLoading: presentation.isLoading))
            .disabled(isDisabled)
        }
    }

    private func editDetailsButton(palette: ChatPalette) -> some View {
        Button(action: onEditDetails) {
            Text("button_edit_details".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, AppSpacing.large)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
