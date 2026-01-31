import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.currentStep == 1 {
                    Step1PhoneView(viewModel: viewModel)
                        .transition(.opacity)
                } else if viewModel.currentStep == 2 {
                    VerifyOTPView(viewModel: viewModel)
                        .transition(.asymmetric(insertion: .move(edge: .trailing),
                                                removal: .move(edge: .leading)))
                } else if viewModel.currentStep == 3 {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.asymmetric(insertion: .move(edge: .trailing),
                                                removal: .move(edge: .leading)))
                }
            }
            .animation(.easeInOut, value: viewModel.currentStep)
            .navigationBarHidden(true)
        }
    }
}

// MARK: - Step 1: Phone Input

struct Step1PhoneView: View {
    @ObservedObject var viewModel: AuthViewModel
    @State private var availableHeight: CGFloat = 0

    private var isCompact: Bool { availableHeight > 0 && availableHeight < 740 }
    private var hPad: CGFloat { isCompact ? 12 : 14 }

    var body: some View {
        OnboardingStepView(step: 1, totalSteps: 3, showBackButton: false) {
            VStack(alignment: .leading, spacing: 0) {

                // Logo
                HStack {
                    Spacer()
                    QarzQursLogo(size: isCompact ? 52 : 61)
                        .foregroundStyle(.white)
                        .padding(.bottom, isCompact ? 16 : 24)
                    Spacer()
                }

                // Title
                Text("Qarz-Qurs")
                    .font(.system(size: isCompact ? 34 : 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .padding(.bottom, isCompact ? 8 : 12)

                Text("Enter your number to get started")
                    .font(.system(size: isCompact ? 16 : 18, weight: .medium))
                    .foregroundStyle(OnboardingColors.textSecondary)
                    .padding(.bottom, isCompact ? 14 : 20)

                // Inputs (tighter horizontal spacing)
                HStack(spacing: isCompact ? 10 : 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("REGION")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)

                        Text("+998")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(OnboardingColors.textPrimary)
                    }
                    .frame(width: isCompact ? 76 : 80, height: 61)
                    .padding(.horizontal, isCompact ? 14 : 16)
                    .padding(.vertical, 14)
                    .background(OnboardingColors.card)
                    .cornerRadius(16)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("PHONE NUMBER")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)

                        Text(viewModel.phone.isEmpty ? "00 000 00 00" : viewModel.formattedPhone)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(viewModel.phone.isEmpty
                                             ? OnboardingColors.textSecondary.opacity(0.3)
                                             : OnboardingColors.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 61)
                    .padding(.horizontal, isCompact ? 14 : 16)
                    .padding(.vertical, 14)
                    .background(OnboardingColors.card)
                    .cornerRadius(16)
                }
                .padding(.bottom, isCompact ? 8 : 12)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, hPad)
            .padding(.top, isCompact ? 6 : 10)
            .readAvailableHeight($availableHeight)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomSurface {
                CustomKeypad(
                    onKeyPress: { viewModel.appendDigit($0) },
                    onDelete: { viewModel.removeDigit() }
                )

                Button {
                    Task { await viewModel.requestOTP() }
                } label: {
                    if viewModel.isLoading {
                        ProgressView().tint(.black)
                    } else {
                        Text("Send Code")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: isCompact ? 52 : 56)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 17, weight: .bold))
                .cornerRadius(16)
                .disabled(viewModel.isLoading || viewModel.phone.count < 9)
                .opacity(viewModel.phone.count < 9 ? 0.5 : 1)
            }
        }
    }

    @ViewBuilder
    private func bottomSurface<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: isCompact ? 12 : 16) {
            content()
        }
        .padding(.horizontal, hPad)
        .padding(.top, isCompact ? 8 : 10)
        .padding(.bottom, 12)
        .background(
            OnboardingColors.background
                .overlay(
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }
}

// MARK: - Step 2: Verify OTP

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @State private var availableHeight: CGFloat = 0

    private var isCompact: Bool { availableHeight > 0 && availableHeight < 740 }
    private var hPad: CGFloat { isCompact ? 12 : 14 }

    var body: some View {
        OnboardingStepView(step: 2, totalSteps: 3, onBack: { viewModel.goBack() }) {
            VStack(alignment: .leading, spacing: 0) {

                HStack {
                    Spacer()
                    QarzQursLogo(size: isCompact ? 52 : 61)
                        .foregroundStyle(.white)
                        .padding(.bottom, isCompact ? 16 : 24)
                    Spacer()
                }

                Text("Verify")
                    .font(.system(size: isCompact ? 34 : 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .padding(.bottom, isCompact ? 8 : 12)

                HStack(spacing: 4) {
                    Text("Code sent to")
                        .font(.system(size: isCompact ? 16 : 18, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)

                    Text("+998 \(viewModel.formattedPhone)")
                        .font(.system(size: isCompact ? 16 : 18, weight: .medium))
                        .foregroundStyle(OnboardingColors.textPrimary)
                }
                .padding(.bottom, isCompact ? 14 : 20)

                HStack(spacing: isCompact ? 10 : 12) {
                    ForEach(0..<6) { index in
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(OnboardingColors.card)
                                .frame(height: isCompact ? 60 : 68)

                            if index < viewModel.otpCode.count {
                                let digit = String(Array(viewModel.otpCode)[index])
                                Text(digit)
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(OnboardingColors.textPrimary)
                            } else {
                                Text("0")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(OnboardingColors.textTertiary.opacity(0.1))
                            }
                        }
                    }
                }
                .padding(.bottom, isCompact ? 10 : 16)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, hPad)
            .padding(.top, isCompact ? 6 : 10)
            .readAvailableHeight($availableHeight)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomSurface {
                CustomKeypad(
                    onKeyPress: { viewModel.appendDigit($0) },
                    onDelete: { viewModel.removeDigit() }
                )

                Button {
                    Task { await viewModel.requestOTP() }
                } label: {
                    Text("Resend code in 0:45")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OnboardingColors.textSecondary)
                }

                Button {
                    Task { await viewModel.verifyOTP(appState: appState) }
                } label: {
                    if viewModel.isLoading {
                        ProgressView().tint(.black)
                    } else {
                        Text("Verify")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: isCompact ? 58 : 64)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 18, weight: .heavy))
                .cornerRadius(isCompact ? 20 : 24)
                .disabled(viewModel.isLoading || viewModel.otpCode.count < 6)
                .opacity(viewModel.otpCode.count < 6 ? 0.5 : 1)
            }
        }
    }

    @ViewBuilder
    private func bottomSurface<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: isCompact ? 12 : 14) {
            content()
        }
        .padding(.horizontal, hPad)
        .padding(.top, isCompact ? 8 : 10)
        .padding(.bottom, 12)
        .background(
            OnboardingColors.background
                .overlay(
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }
}

// MARK: - Step 3: Profile Setup

struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @State private var availableHeight: CGFloat = 0

    private var isCompact: Bool { availableHeight > 0 && availableHeight < 740 }
    private var hPad: CGFloat { isCompact ? 12 : 14 }

    var body: some View {
        OnboardingStepView(step: 3, totalSteps: 3, onBack: { viewModel.goBack() }) {
            VStack(alignment: .leading, spacing: 0) {

                VStack(alignment: .leading, spacing: 10) {
                    Text("Profile")
                        .font(.system(size: isCompact ? 38 : 44, weight: .heavy, design: .rounded))
                        .foregroundStyle(OnboardingColors.textPrimary)

                    Text("How should we call you?")
                        .font(.system(size: isCompact ? 18 : 20, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                }
                .padding(.bottom, isCompact ? 26 : 40)

                HStack {
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(OnboardingColors.card)
                            .frame(width: isCompact ? 110 : 128, height: isCompact ? 110 : 128)
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.05), lineWidth: 1)
                            )

                        Image(systemName: "plus")
                            .font(.system(size: isCompact ? 30 : 36))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                    Spacer()
                }
                .padding(.bottom, isCompact ? 26 : 40)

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
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .tint(OnboardingColors.textPrimary)
                    .textContentType(.name)
                }
                .padding(20)
                .background(OnboardingColors.card)
                .cornerRadius(16)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.top, 10)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, hPad)
            .padding(.top, isCompact ? 6 : 10)
            .readAvailableHeight($availableHeight)
            .onAppear {
                Task { await viewModel.fetchCurrentUser() }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomSurface {
                Button {
                    Task { await viewModel.updateProfile(appState: appState) }
                } label: {
                    if viewModel.isLoading {
                        ProgressView().tint(.black)
                    } else {
                        Text("Finish")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: isCompact ? 60 : 68)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 20, weight: .heavy))
                .cornerRadius(isCompact ? 28 : 34)
                .disabled(viewModel.isLoading || viewModel.fullName.isEmpty)
                .opacity(viewModel.fullName.isEmpty ? 0.5 : 1)
                .shadow(radius: 10)

                Button {
                    Task { await viewModel.skipProfileSetup(appState: appState) }
                } label: {
                    Text("Skip")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
            }
        }
    }

    @ViewBuilder
    private func bottomSurface<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: isCompact ? 10 : 12) {
            content()
        }
        .padding(.horizontal, hPad)
        .padding(.top, isCompact ? 8 : 10)
        .padding(.bottom, 12)
        .background(
            OnboardingColors.background
                .overlay(
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }
}

// MARK: - Height reader (to switch compact layout without scrolling)

private struct AvailableHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private extension View {
    func readAvailableHeight(_ height: Binding<CGFloat>) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: AvailableHeightKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(AvailableHeightKey.self) { height.wrappedValue = $0 }
    }
}


