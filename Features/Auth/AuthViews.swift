
import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 16) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.tint)
                        
                        Text("Qarz-Qurs")
                            .font(.largeTitle)
                            .bold()
                        
                        Text("Split expenses with friends")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                }
                .listRowBackground(Color.clear)
                
                Section {
                    TextField("Phone Number", text: $viewModel.phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                } header: {
                    Text("Sign In")
                } footer: {
                    Text("Enter your phone number to receive a verification code")
                }
                
                if let error = viewModel.errorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.callout)
                    }
                }
                
                Section {
                    Button {
                        Task {
                            await viewModel.requestOTP()
                        }
                    } label: {
                        if viewModel.isLoading {
                            HStack {
                                Spacer()
                                ProgressView()
                                Spacer()
                            }
                        } else {
                            Text("Continue")
                                .frame(maxWidth: .infinity)
                                .bold()
                        }
                    }
                    .disabled(viewModel.isLoading || viewModel.phone.isEmpty)
                }
            }
            .navigationTitle("Welcome")
            .navigationBarTitleDisplayMode(.large)
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
            .keyboardToolbar()
            .navigationDestination(isPresented: $viewModel.navigateToVerify) {
                VerifyOTPView(viewModel: viewModel)
            }
        }
    }
}

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @FocusState private var isCodeFocused: Bool
    
    var body: some View {
        Form {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: "envelope.badge.shield.half.filled")
                        .font(.system(size: 50))
                        .foregroundStyle(.tint)
                    
                    Text("Verification Code")
                        .font(.title2)
                        .bold()
                    
                    Text("Enter the code sent to")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Text(viewModel.phone)
                        .font(.subheadline)
                        .bold()
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
            .listRowBackground(Color.clear)
            
            Section {
                TextField("Code", text: $viewModel.otpCode)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .multilineTextAlignment(.center)
                    .font(.title)
                    .bold()
                    .focused($isCodeFocused)
            } header: {
                Text("Enter Code")
            } footer: {
                Text("Check your messages for the 6-digit verification code")
            }
            
            if let error = viewModel.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
                }
            }
            
            Section {
                Button {
                    Task {
                        await viewModel.verifyOTP(appState: appState)
                    }
                } label: {
                    if viewModel.isLoading {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    } else {
                        Text("Verify and Sign In")
                            .frame(maxWidth: .infinity)
                            .bold()
                    }
                }
                .disabled(viewModel.isLoading || viewModel.otpCode.isEmpty)
            }
            
            Section {
                Button {
                    Task {
                        await viewModel.requestOTP()
                    }
                } label: {
                    Text("Resend Code")
                        .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isLoading)
            }
        }
        .navigationTitle("Verify")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .keyboardToolbar()
        .dismissKeyboardOnTap()
        .onAppear {
            isCodeFocused = true
        }
    }
}
