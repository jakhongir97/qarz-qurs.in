
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var isLoading = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()
                
                VStack(spacing: 32) {
                    // Header Icon
                    ZStack {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(.white.opacity(0.1))
                            .frame(width: 80, height: 80)
                        
                        Image(systemName: "person.fill")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(.top, 40)
                    
                    VStack(spacing: 8) {
                        Text("Edit Name")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                        
                        Text("Update your display name")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color(hex: "8E8E93"))
                    }
                    
                    // Form Inputs
                    VStack(spacing: 20) {
                        // First Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("FIRST NAME")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))
                            
                            TextField("", text: $firstName, prompt: Text("First name").foregroundColor(.white.opacity(0.3)))
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .textContentType(.givenName)
                        }
                        
                        // Last Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("LAST NAME")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))
                            
                            TextField("", text: $lastName, prompt: Text("Last name").foregroundColor(.white.opacity(0.3)))
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .textContentType(.familyName)
                        }
                    }
                    .padding(.horizontal, 24)
                    
                    // Save Button
                    Button {
                        Task {
                            isLoading = true
                            let success = await appState.updateName(firstName: firstName, lastName: lastName)
                            isLoading = false
                            if success {
                                dismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isLoading {
                                ProgressView()
                                    .tint(.black)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                
                                Text("Save")
                                    .font(.system(size: 17, weight: .bold))
                            }
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .opacity(firstName.isEmpty || lastName.isEmpty ? 0.5 : 1.0)
                    }
                    .disabled(isLoading || firstName.isEmpty || lastName.isEmpty)
                    .padding(.horizontal, 24)
                    
                    Spacer()
                }
            }
            .navigationTitle("Edit Name")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                // Pre-populate with current user's name
                firstName = appState.currentUser?.firstName ?? ""
                lastName = appState.currentUser?.lastName ?? ""
            }
        }
    }
}
