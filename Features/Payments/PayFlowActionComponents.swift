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
                    .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                    .frame(maxWidth: expand ? .infinity : nil)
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

/// The dispute prompt, wherever the Dispute pill lives (pay result card,
/// activity inbox, pair chat).
///
/// A dispute is terminal — the request goes to DISPUTED and there is no appeal,
/// no message and no re-open — and the receiver had no way to say why. `reason`
/// is the one field the endpoint accepts, so this is the only place it can ever
/// be filled in. Optional by design: leaving it empty still disputes, and the
/// server writes its own canned sentence.
///
/// Was an `alert`. It is a sheet now because handoff §13.8.1 requires this field
/// to be screened in the composer and §13.8.2 requires that screening to be
/// advisory — a combination an alert cannot render. See `CashRequestReasonSheet`.
/// The modifier's signature is unchanged, so every mount point is untouched.
struct CashDisputeReasonAlert: ViewModifier {
    @Binding var isPresented: Bool
    /// The money at stake, restated so a terminal action is never taken against
    /// a request the reader cannot identify.
    let message: String
    let onDispute: (String) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                CashRequestReasonSheet(
                    title: "cash_request_dispute_title".localized,
                    message: message,
                    hint: "cash_request_dispute_reason_hint".localized,
                    placeholder: "cash_request_dispute_reason_placeholder".localized,
                    confirmTitle: "button_dispute".localized,
                    onConfirm: { submitted in
                        isPresented = false
                        onDispute(submitted)
                    },
                    onCancel: { isPresented = false }
                )
            }
    }
}

extension View {
    func cashDisputeReasonAlert(
        isPresented: Binding<Bool>,
        message: String,
        onDispute: @escaping (String) -> Void
    ) -> some View {
        modifier(
            CashDisputeReasonAlert(
                isPresented: isPresented,
                message: message,
                onDispute: onDispute
            )
        )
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
        .appScreenGutter()
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.xSmall)
        .background(
            palette.background
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(palette.border.opacity(0.9))
                        .frame(height: 1)
                }
                // Extend the opaque fill through the home-indicator strip so the
                // scroll content behind the pinned bar can't peek out beneath it.
                .ignoresSafeArea(.container, edges: .bottom)
        )
    }
}

struct PayFlowBottomActionBar: View {
    let colorScheme: ColorScheme
    let stage: PayFlowStage
    let isLoading: Bool
    let isNothingToPayState: Bool
    /// Why the form cannot continue yet, if it cannot. Grey buttons that never
    /// say why read as broken.
    var incompleteReason: String? = nil
    let onPreview: () -> Void
    let onExecute: () -> Void
    let onEditDetails: () -> Void

    private var presentation: PayFlowBottomBarPresentation {
        PayFlowComponentSupport.bottomBarPresentation(
            stage: stage,
            isLoading: isLoading,
            isNothingToPayState: isNothingToPayState,
            incompleteReason: incompleteReason
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xSmall) {
            // Same anatomy as the create forms: the missing precondition sits
            // with the button it is blocking, above it, never below the fold.
            if let disabledReason = presentation.disabledReason {
                Text(disabledReason)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            primaryActionView

            if presentation.showsEditDetails {
                editDetailsButton(palette: palette)
            }
        }
        .animation(AppMotion.quick, value: presentation.disabledReason)
        .appScreenGutter()
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.xSmall)
        .background(
            palette.background
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(palette.border.opacity(0.9))
                        .frame(height: 1)
                }
                // Extend the opaque fill through the home-indicator strip so the
                // scroll content behind the pinned bar can't peek out beneath it.
                .ignoresSafeArea(.container, edges: .bottom)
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
            // A disabled button is still reachable by VoiceOver, so the reason
            // has to travel with it and not only with the caption above.
            .accessibilityHint(presentation.disabledReason ?? "")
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
                .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
