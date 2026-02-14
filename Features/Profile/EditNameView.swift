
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
                            .font(.system(size: 32))
                            .foregroundStyle(.blue)
                    }
                    .padding(.top, 40)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("edit_name_title".localized)
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("edit_name_subtitle".localized)
                            .font(.subheadline)
                            .foregroundStyle(Color(hex: "8E8E93"))
                    }
                    
                    // Form Inputs
                    VStack(spacing: 20) {
                        // First Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("label_first_name".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(Color(hex: "8E8E93"))
                            
                            TextField("", text: $firstName, prompt: Text("placeholder_first_name".localized).foregroundColor(.white.opacity(0.3)))
                                .padding()
                                .background(Color(hex: "1C1C1E"))
                                .cornerRadius(10)
                                .foregroundStyle(.white)
                                .textContentType(.givenName)
                        }
                        
                        // Last Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("label_last_name".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(Color(hex: "8E8E93"))
                            
                            TextField("", text: $lastName, prompt: Text("placeholder_last_name".localized).foregroundColor(.white.opacity(0.3)))
                                .padding()
                                .background(Color(hex: "1C1C1E"))
                                .cornerRadius(10)
                                .foregroundStyle(.white)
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
                                    .tint(.white)
                            } else {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("save".localized)
                                        .fontWeight(.bold)
                                }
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
            .navigationTitle("edit_name_title".localized)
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
