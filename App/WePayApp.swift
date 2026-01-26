
import SwiftUI

@main
struct WePayApp: App {
    @StateObject var appState = AppState()

    var body: some Scene {
        WindowGroup {
            if appState.isLoggedIn {
                MainTabView()
                    .environmentObject(appState)
            } else {
                RequestOTPView()
                    .environmentObject(appState)
            }
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            
            NavigationStack {
                GroupsListView()
            }
            .tabItem {
                Label("Groups", systemImage: "person.3.fill")
            }
            
            NavigationStack {
                Text("Activity")
                    .navigationTitle("Activity")
            }
            .tabItem {
                Label("Activity", systemImage: "chart.line.uptrend.xyaxis")
            }
            
            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person.circle.fill")
            }
        }
    }
}


struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    @State private var showEditName = false
    @State private var showDeleteConfirmation = false
    
    var body: some View {
        List {
            if let user = appState.currentUser {
                Section {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .resizable()
                            .frame(width: 60, height: 60)
                            .foregroundStyle(.tint)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            if let firstName = user.firstName, let lastName = user.lastName {
                                Text("\(firstName) \(lastName)")
                                    .font(.title2)
                                    .bold()
                            }
                            Text(user.phone ?? "No phone")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                }
                
                Section {
                    Button {
                        showEditName = true
                    } label: {
                        Label("Edit Name", systemImage: "pencil")
                    }
                    
                    NavigationLink(destination: ContactsView()) {
                        Label("Contacts", systemImage: "person.2")
                    }
                } header: {
                    Text("Account")
                }
            }
            
            Section {
                Button {
                    Task {
                        await appState.logout()
                    }
                } label: {
                    Label("Log Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
            
            Section {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    Label("Delete Account", systemImage: "trash")
                }
            } footer: {
                Text("This action cannot be undone")
            }
        }
        .navigationTitle("Profile")
        .sheet(isPresented: $showEditName) {
            if let user = appState.currentUser {
                EditNameView(user: user)
            }
        }
        .confirmationDialog("Delete Account?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete Account", role: .destructive) {
                Task {
                    _ = await appState.deleteAccount()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your account and all data will be permanently deleted")
        }
    }
}
