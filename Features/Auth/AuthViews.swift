import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.currentStep == 1 {
                    Step1PhoneView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 2 {
                    VerifyOTPView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                }
            }
            .animation(.snappy(duration: 0.32, extraBounce: 0), value: viewModel.currentStep)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

// MARK: - Step 1: Phone Input

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel

    var body: some View {
        AuthScaffold(step: 1, totalSteps: 3, showBackButton: false, onBack: nil) { m in
            VStack(alignment: .leading, spacing: m.sectionSpacing) {
                AuthTitleBlock(
                    title: "Enter your phone",
                    subtitle: "We’ll send you a secure 6‑digit code.",
                    metrics: m
                )

                AuthCard(metrics: m) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("REGION")
                            Text("+998")
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(OnboardingColors.textPrimary)
                        }
                        .frame(width: 80, alignment: .leading)

                        Divider()
                            .background(OnboardingColors.cardFocus)

                        VStack(alignment: .leading, spacing: 6) {
                            AuthFieldLabel("PHONE NUMBER")
                            Text(viewModel.phone.isEmpty ? "00 000 00 00" : viewModel.formattedPhone)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(viewModel.phone.isEmpty
                                                 ? OnboardingColors.textSecondary.opacity(0.5)
                                                 : OnboardingColors.textPrimary)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: m.fieldHeight)
                }

                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { m in
            VStack(spacing: m.keypadToButtonSpacing) {
                CustomKeypad(
                    onKeyPress: { viewModel.appendDigit($0) },
                    onDelete: { viewModel.removeDigit() },
                    buttonHeight: m.keypadButtonHeight,
                    spacing: m.keypadSpacing
                )

                AuthPrimaryButton(
                    title: "Send Code",
                    isLoading: viewModel.isLoading,
                    isEnabled: viewModel.phone.count >= 9,
                    metrics: m
                ) {
                    Task { await viewModel.requestOTP() }
                }
            }
        }
    }
}

// MARK: - Step 2: Verify OTP

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState

    var body: some View {
        AuthScaffold(step: 2, totalSteps: 3, showBackButton: true, onBack: { viewModel.goBack() }) { m in
            VStack(alignment: .leading, spacing: m.sectionSpacing) {
                AuthTitleBlock(
                    title: "Verify your phone",
                    subtitle: "Enter the code sent to +998 \(viewModel.formattedPhone)",
                    metrics: m
                )

                OTPRow(code: viewModel.otpCode, metrics: m)

                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { m in
            VStack(spacing: m.keypadToButtonSpacing) {
                CustomKeypad(
                    onKeyPress: { viewModel.appendDigit($0) },
                    onDelete: { viewModel.removeDigit() },
                    buttonHeight: m.keypadButtonHeight,
                    spacing: m.keypadSpacing
                )

                VStack(spacing: m.bottomSpacing) {
                    AuthSecondaryButton(title: "Resend Code", metrics: m) {
                        Task { await viewModel.requestOTP() }
                    }

                    AuthPrimaryButton(
                        title: "Verify",
                        isLoading: viewModel.isLoading,
                        isEnabled: viewModel.otpCode.count == 6,
                        metrics: m
                    ) {
                        Task { await viewModel.verifyOTP(appState: appState) }
                    }
                }
            }
        }
    }
}

// MARK: - Step 3: Profile Setup

struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState

    var body: some View {
        AuthScaffold(step: 3, totalSteps: 3, showBackButton: true, onBack: { viewModel.goBack() }) { m in
            VStack(alignment: .leading, spacing: m.sectionSpacing) {
                AuthTitleBlock(
                    title: "Set your name",
                    subtitle: "This helps your friends recognize you.",
                    metrics: m
                )

                AuthAvatarPlaceholder(metrics: m)

                AuthCard(metrics: m) {
                    VStack(alignment: .leading, spacing: 8) {
                        AuthFieldLabel("FULL NAME")

                        TextField(
                            "",
                            text: $viewModel.fullName,
                            prompt: Text("Enter your name").foregroundColor(OnboardingColors.textSecondary)
                        )
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .tint(OnboardingColors.textPrimary)
                        .textInputAutocapitalization(.words)
                        .textContentType(.name)
                    }
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .onAppear { Task { await viewModel.fetchCurrentUser() } }
        } bottom: { m in
            VStack(spacing: m.bottomSpacing) {
                AuthPrimaryButton(
                    title: "Finish",
                    isLoading: viewModel.isLoading,
                    isEnabled: !viewModel.fullName.isEmpty,
                    metrics: m
                ) {
                    Task { await viewModel.updateProfile(appState: appState) }
                }

                AuthSecondaryButton(title: "Skip for now", metrics: m) {
                    Task { await viewModel.skipProfileSetup(appState: appState) }
                }
            }
        }
    }
}

// MARK: - Components

private struct AuthTitleBlock: View {
    let title: String
    let subtitle: String
    let metrics: AuthMetrics

    var body: some View {
        VStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: metrics.titleSize, weight: .heavy, design: .rounded))
                .foregroundStyle(OnboardingColors.textPrimary)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(.system(size: metrics.subtitleSize, weight: .medium))
                .foregroundStyle(OnboardingColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

private struct AuthFieldLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(OnboardingColors.textTertiary)
    }
}

private struct AuthCard<Content: View>: View {
    let metrics: AuthMetrics
    let content: Content

    init(metrics: AuthMetrics, @ViewBuilder content: () -> Content) {
        self.metrics = metrics
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, metrics.cardPaddingHorizontal)
            .padding(.vertical, metrics.cardPaddingVertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OnboardingColors.card)
            .clipShape(RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                    .stroke(OnboardingColors.cardFocus, lineWidth: 1)
            )
    }
}

private struct AuthAvatarPlaceholder: View {
    let metrics: AuthMetrics

    var body: some View {
        HStack {
            Spacer()
            ZStack {
                Circle()
                    .fill(OnboardingColors.card)
                    .frame(width: metrics.isCompact ? 96 : 112, height: metrics.isCompact ? 96 : 112)
                    .overlay(Circle().stroke(OnboardingColors.cardFocus, lineWidth: 1))

                Image(systemName: "camera.fill")
                    .font(.system(size: metrics.isCompact ? 22 : 26, weight: .semibold))
                    .foregroundStyle(OnboardingColors.textSecondary)
            }
            Spacer()
        }
    }
}

private struct OTPRow: View {
    let code: String
    let metrics: AuthMetrics

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { idx in
                ZStack {
                    RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                        .fill(OnboardingColors.card)
                        .frame(height: metrics.otpBoxHeight)
                        .overlay(
                            RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                                .stroke(OnboardingColors.cardFocus, lineWidth: 1)
                        )

                    if idx < code.count {
                        let digit = String(Array(code)[idx])
                        Text(digit)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .monospacedDigit()
                    } else {
                        Text("•")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textTertiary.opacity(0.4))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct AuthErrorText: View {
    let message: String?

    init(_ message: String?) {
        self.message = message
    }

    var body: some View {
        if let message, !message.isEmpty {
            Text(message)
                .foregroundStyle(OnboardingColors.error)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
        }
    }
}
