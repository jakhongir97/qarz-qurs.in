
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
                        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
                } else if viewModel.currentStep == 3 {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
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
    
    var body: some View {
        OnboardingStepView(step: 1, totalSteps: 3, showBackButton: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Logo Area
                HStack {
                    Spacer()
                    QarzQursLogo(size: 61)
                        .foregroundStyle(.white)
                        .padding(.bottom, 32)
                    
                    Spacer()
                }
                
                // Title
                Text("Qarz-Qurs")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .padding(.bottom, 12)
                
                Text("Enter your number to get started")
                    .font(.system(size: 18, weight: .medium, design: .default))
                    .foregroundStyle(OnboardingColors.textSecondary)
                    .padding(.bottom, 24)
                
                // Input Fields
                HStack(spacing: 12) {
                    // Region
                    VStack(alignment: .leading, spacing: 4) {
                        Text("REGION")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)
                        Text("+998")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(OnboardingColors.textPrimary)
                    }
                    .frame(width: 80, height: 61)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(OnboardingColors.card)
                    .cornerRadius(16)
                    
                    // Phone Number
                    VStack(alignment: .leading, spacing: 4) {
                        Text("PHONE NUMBER")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(OnboardingColors.textTertiary)
                        
                        Text(viewModel.phone.isEmpty ? "00 000 00 00" : viewModel.formattedPhone)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(viewModel.phone.isEmpty ? OnboardingColors.textSecondary.opacity(0.3) : OnboardingColors.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 61)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(OnboardingColors.card)
                    .cornerRadius(16)
                }
                .padding(.bottom, 20)
                
                // Keypad
                CustomKeypad(onKeyPress: { digit in
                    viewModel.appendDigit(digit)
                }, onDelete: {
                    viewModel.removeDigit()
                })
                
                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 8)
                }
                
                Button {
                    Task {
                        await viewModel.requestOTP()
                    }
                } label: {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Send Code")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 17, weight: .bold))
                .cornerRadius(16)
                .disabled(viewModel.isLoading || viewModel.phone.count < 9)
                .opacity(viewModel.phone.count < 9 ? 0.5 : 1)
            }
            .safeAreaPadding(.bottom, 40)
        }
    }
}

// MARK: - Step 2: Verify OTP
struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        OnboardingStepView(step: 2, totalSteps: 3, onBack: { viewModel.goBack() }) {
            VStack(alignment: .leading, spacing: 0) {
                // Logo
                HStack {
                    Spacer()
                    QarzQursLogo(size: 61)
                        .foregroundStyle(.white)
                        .padding(.bottom, 32)
                    
                    Spacer()
                }
                
                Text("Verify")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .padding(.bottom, 12)
                
                HStack(spacing: 4) {
                    Text("Code sent to")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                    Text("+998 \(viewModel.formattedPhone)")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(OnboardingColors.textPrimary)
                }
                .padding(.bottom, 24)
                
                // OTP Input
                HStack(spacing: 12) {
                    ForEach(0..<6) { index in
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(OnboardingColors.card)
                                .frame(height: 68)
                            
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
                .padding(.bottom, 40)
                
                // Keypad
                CustomKeypad(onKeyPress: { digit in
                    viewModel.appendDigit(digit)
                }, onDelete: {
                    viewModel.removeDigit()
                })
                .padding(.bottom, 20)
                
                Button {
                    Task {
                        await viewModel.requestOTP()
                    }
                } label: {
                    Text("Resend code in 0:45")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OnboardingColors.textSecondary)
                }
                .padding(.bottom, 12)
                
                Spacer(minLength: 20)
                
                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.bottom, 8)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                
                Button {
                    Task {
                        await viewModel.verifyOTP(appState: appState)
                    }
                } label: {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Verify")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 18, weight: .heavy))
                .cornerRadius(24)
                .disabled(viewModel.isLoading || viewModel.otpCode.count < 6)
                .opacity(viewModel.otpCode.count < 6 ? 0.5 : 1)
            }
            .safeAreaPadding(.bottom, 40)
        }
    }
}

// MARK: - Step 3: Profile Setup
struct ProfileSetupView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        OnboardingStepView(step: 3, totalSteps: 3, onBack: { viewModel.goBack() }) {
            VStack(alignment: .leading, spacing: 0) {
                
                // Header
                VStack(alignment: .leading, spacing: 12) {
                    Text("Profile")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                        .foregroundStyle(OnboardingColors.textPrimary)
                    
                    Text("How should we call you?")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(OnboardingColors.textSecondary)
                }
                .padding(.bottom, 56)
                
                // Avatar
                HStack {
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(OnboardingColors.card)
                            .frame(width: 128, height: 128)
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.05), lineWidth: 1)
                            )
                        
                        Image(systemName: "plus")
                            .font(.system(size: 36))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                    Spacer()
                }
                .padding(.bottom, 64)
                
                // Input
                VStack(alignment: .leading, spacing: 8) {
                    Text("FULL NAME")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2.0)
                        .foregroundStyle(OnboardingColors.textTertiary)
                    
                    TextField("", text: $viewModel.fullName, prompt: Text("Enter your name").foregroundColor(OnboardingColors.textTertiary))
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(OnboardingColors.textPrimary)
                        .tint(OnboardingColors.textPrimary)
                }
                .padding(24)
                .background(OnboardingColors.card)
                .cornerRadius(16)
                
                Spacer()
                
                if let error = viewModel.errorMessage {
                    Text(error)
                        .foregroundStyle(OnboardingColors.error)
                        .font(.caption)
                        .padding(.bottom, 8)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                
                Button {
                    Task {
                        await viewModel.updateProfile(appState: appState)
                    }
                } label: {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Text("Finish")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 68)
                .background(Color.white)
                .foregroundStyle(.black)
                .font(.system(size: 20, weight: .heavy))
                .cornerRadius(34)
                .disabled(viewModel.isLoading || viewModel.fullName.isEmpty)
                .opacity(viewModel.fullName.isEmpty ? 0.5 : 1)
                .shadow(radius: 10)
                .padding(.bottom, 12)
                
                // Skip Button
                Button {
                    Task {
                        await viewModel.skipProfileSetup(appState: appState)
                    }
                } label: {
                    Text("Skip")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
            }
            .safeAreaPadding(.bottom, 40)
            .onAppear {
                Task {
                    await viewModel.fetchCurrentUser()
                }
            }
        }
    }
}
