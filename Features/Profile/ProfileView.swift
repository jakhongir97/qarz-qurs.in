
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    
    @State private var pushNotifications = true
    @State private var privacyMode = false
    @State private var faceID = true
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // User Info
                    VStack(spacing: 4) {
                        Circle()
                            .fill(AppColors.cardDark)
                            .frame(width: 96, height: 96)
                            .overlay(
                                Circle()
                                    .stroke(AppColors.surface, lineWidth: 1)
                            )
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.system(size: 40))
                                    .foregroundStyle(.white)
                            )
                            .padding(.bottom, 16)
                        
                        
                        Text(appState.currentUser?.fullName ?? "User")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(.white)
                        
                        Text(appState.currentUser?.phone ?? "No phone")
                            .font(.system(size: 14))
                            .foregroundStyle(AppColors.muted)
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                    
                    // Group 1
                    VStack(spacing: 12) {
                        NavigationLink(destination: EditNameView()) {
                            SettingsRow(title: "Display Name", value: appState.currentUser?.fullName ?? "Not set", icon: "chevron.right")
                        }
                    }
                    
                    // Group 2
                    VStack(spacing: 12) {
                        SettingsToggleRow(title: "Push Notifications", isOn: $pushNotifications)
                        SettingsRow(title: "Currency", value: "USD ($)", icon: "chevron.right")
                    }
                    
                    // Group 3
                    VStack(spacing: 12) {
                        SettingsToggleRow(title: "Privacy Mode", isOn: $privacyMode)
                        SettingsToggleRow(title: "Face ID", isOn: $faceID)
                    }
                    
                    // Actions
                    VStack(spacing: 16) {
                        Button {
                            Task {
                                await appState.logout()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("Logout")
                                    .font(.system(size: 16, weight: .bold))
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 30)
                                    .stroke(.white, lineWidth: 1)
                            )
                        }
                        
                        Button {
                            Task {
                                _ = await appState.deleteAccount()
                            }
                        } label: {
                            Text("Delete Account")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(AppColors.muted)
                        }
                    }
                    .padding(.top, 24)
                    
                    Text("WePay v2.4.0")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(AppColors.muted)
                        .padding(.top, 40)
                        .padding(.bottom, 100)
                }
                .padding(.horizontal, 24)
            }
        }
        .navigationTitle("Profile")
    }
}

// MARK: - Components (Kept same)

struct SettingsRow: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            
            Spacer()
            
            HStack(spacing: 8) {
                Text(value)
                    .font(.system(size: 16))
                    .foregroundStyle(AppColors.muted)
                
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppColors.muted)
            }
        }
        .padding(20)
        .background(AppColors.surface)
        .cornerRadius(16) // rounded-2xl
    }
}

struct SettingsToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    
    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            
            Spacer()
            
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isOn ? Color.white : Color(hex: "333333"))
                    .frame(width: 44, height: 24)
                
                Circle()
                    .fill(isOn ? Color.black : Color.white)
                    .frame(width: 20, height: 20)
                    .padding(2)
            }
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isOn.toggle()
                }
            }
        }
        .padding(20)
        .background(AppColors.surface)
        .cornerRadius(20)
    }
}
