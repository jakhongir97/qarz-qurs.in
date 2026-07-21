import SwiftUI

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
                            .tint(AppColors.onPrimary)
                    }
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppColors.onPrimary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.medium)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 56)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .disabled(isDisabled)
        case .execute(let title, let isDisabled, let isDimmed):
            Button(action: onExecute) {
                HStack(spacing: AppSpacing.small) {
                    if presentation.isLoading {
                        ProgressView()
                            .tint(AppColors.onPrimary)
                    }
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(AppColors.onPrimary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.medium)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 56)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .disabled(isDisabled)
            .opacity(isDimmed ? 0.6 : 1)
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
