
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var isLoading = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }
    
    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()
                
                VStack(spacing: 32) {
                    // Header Icon
                    ZStack {
                        Image(systemName: "person.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(AppColors.info)
                    }
                    .frame(width: 80, height: 80)
                    .chatCardStyle(cornerRadius: 24)
                    .padding(.top, 40)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("edit_name_title".localized)
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("edit_name_subtitle".localized)
                            .font(.subheadline)
                            .foregroundStyle(palette.textSecondary)
                    }
                    
                    // Form Inputs
                    VStack(spacing: 20) {
                        // First Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("label_first_name".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(palette.textSecondary)
                            
                            TextField("", text: $firstName, prompt: Text("placeholder_first_name".localized).foregroundColor(palette.textSecondary))
                                .padding()
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                                .foregroundStyle(.primary)
                                .textContentType(.givenName)
                        }
                        
                        // Last Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("label_last_name".localized)
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(palette.textSecondary)
                            
                            TextField("", text: $lastName, prompt: Text("placeholder_last_name".localized).foregroundColor(palette.textSecondary))
                                .padding()
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                                .foregroundStyle(.primary)
                                .textContentType(.familyName)
                        }
                    }
                    .padding(18)
                    .chatCardStyle(cornerRadius: 22)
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
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(AppColors.primary)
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
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                // Pre-populate with current user's name
                firstName = appState.currentUser?.firstName ?? ""
                lastName = appState.currentUser?.lastName ?? ""
            }
        }
    }
}
