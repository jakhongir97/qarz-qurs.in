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
            VStack(alignment: .leading, spacing: 16) {

                HStack {
                    Spacer()
                    QarzQursLogo(size: m.logoSize, variant: .lockup, animateWordmark: true)
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.bottom, 6)

                Text("Enter your number to get started")
                    .font(.system(size: m.subtitleSize, weight: .medium))
                    .foregroundStyle(OnboardingColors.textSecondary)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("REGION")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)

                        Text("+998")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textPrimary)
                    }
                    .frame(width: 86, height: m.fieldHeight, alignment: .leading)
                    .padding(.horizontal, 16)
                    .background(OnboardingColors.card)
                    .cornerRadius(m.cardRadius)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("PHONE NUMBER")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)

                        Text(viewModel.phone.isEmpty ? "00 000 00 00" : viewModel.formattedPhone)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(viewModel.phone.isEmpty
                                             ? OnboardingColors.textSecondary.opacity(0.3)
                                             : OnboardingColors.textPrimary)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, minHeight: m.fieldHeight, alignment: .leading)
                    .padding(.horizontal, 16)
                    .background(OnboardingColors.card)
                    .cornerRadius(m.cardRadius)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                }
            }
        } bottom: { m in
            CustomKeypad(
                onKeyPress: { viewModel.appendDigit($0) },
                onDelete: { viewModel.removeDigit() }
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

// MARK: - Step 2: Verify OTP

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState

    var body: some View {
        AuthScaffold(step: 2, totalSteps: 3, showBackButton: true, onBack: { viewModel.goBack() }) { m in
            VStack(alignment: .leading, spacing: 16) {

                HStack {
                    Spacer()
                    QarzQursLogo(size: m.logoSize, variant: .lockup, animateWordmark: true)
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.bottom, 2)

                Text("Verify")
                    .font(.system(size: m.titleSize, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)

                HStack(spacing: 6) {
                    Text("Code sent to")
                        .font(.system(size: m.subtitleSize, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)

                    Text("+998 \(viewModel.formattedPhone)")
                        .font(.system(size: m.subtitleSize, weight: .medium))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .monospacedDigit()
                }

                HStack(spacing: 10) {
                    ForEach(0..<6, id: \.self) { idx in
                        ZStack {
                            RoundedRectangle(cornerRadius: m.cardRadius)
                                .fill(OnboardingColors.card)
                                .frame(height: m.otpBoxHeight)

                            if idx < viewModel.otpCode.count {
                                let digit = String(Array(viewModel.otpCode)[idx])
                                Text(digit)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(OnboardingColors.textPrimary)
                                    .monospacedDigit()
                            } else {
                                Text("0")
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(OnboardingColors.textTertiary.opacity(0.12))
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                }
            }
        } bottom: { m in
            CustomKeypad(
                onKeyPress: { viewModel.appendDigit($0) },
                onDelete: { viewModel.removeDigit() }
            )

            AuthTextButton(title: "Resend code in 0:45") {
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

// MARK: - Step 3: Profile Setup
struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState

    var body: some View {
        AuthScaffold(step: 3, totalSteps: 3, showBackButton: true, onBack: { viewModel.goBack() }) { m in
            VStack(alignment: .leading, spacing: 16) {

                HStack {
                    Spacer()
                    QarzQursLogo(size: m.logoSize, variant: .lockup, animateWordmark: true)
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.bottom, 2)

                Text("Profile")
                    .font(.system(size: m.titleSize, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)

                Text("How should we call you?")
                    .font(.system(size: m.subtitleSize, weight: .medium))
                    .foregroundStyle(OnboardingColors.textSecondary)

                HStack {
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(OnboardingColors.card)
                            .frame(width: m.isCompact ? 104 : 120, height: m.isCompact ? 104 : 120)
                            .overlay(Circle().stroke(Color.white.opacity(0.06), lineWidth: 1))

                        Image(systemName: "plus")
                            .font(.system(size: m.isCompact ? 28 : 32, weight: .semibold))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                    Spacer()
                }
                .padding(.top, 6)
                .padding(.bottom, 6)

                VStack(alignment: .leading, spacing: 8) {
                    Text("FULL NAME")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2.0)
                        .foregroundStyle(OnboardingColors.textTertiary)

                    TextField(
                        "",
                        text: $viewModel.fullName,
                        prompt: Text("Enter your name").foregroundColor(OnboardingColors.textTertiary)
                    )
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .tint(OnboardingColors.textPrimary)
                    .textContentType(.name)
                }
                .padding(18)
                .background(OnboardingColors.card)
                .cornerRadius(m.cardRadius)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                }
            }
            .onAppear { Task { await viewModel.fetchCurrentUser() } }
        } bottom: { m in
            AuthPrimaryButton(
                title: "Finish",
                isLoading: viewModel.isLoading,
                isEnabled: !viewModel.fullName.isEmpty,
                metrics: m
            ) {
                Task { await viewModel.updateProfile(appState: appState) }
            }

            AuthTextButton(title: "Skip") {
                Task { await viewModel.skipProfileSetup(appState: appState) }
            }
        }
    }
}


