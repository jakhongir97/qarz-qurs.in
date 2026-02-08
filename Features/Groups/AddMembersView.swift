
import SwiftUI

struct AddMembersView: View {
    let groupId: Int
    @ObservedObject var groupViewModel: GroupDetailViewModel
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var searchText = ""
    @State private var selectedUserIds: Set<Int> = []
    
    var filteredUsers: [User] {
        if searchText.isEmpty {
            return usersViewModel.users
        }
        return usersViewModel.users.filter { user in
            user.fullName.localizedCaseInsensitiveContains(searchText) ||
            user.phone?.contains(searchText) == true
        }
    }
    
    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            ChatBackground()
            
            if usersViewModel.isLoading {
                ProgressView()
                    .tint(.primary)
            } else {
                VStack(spacing: 0) {
                    // Search Bar
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 20))
                            .foregroundStyle(palette.textSecondary)
                        
                        TextField("Search contacts...", text: $searchText)
                            .font(.system(size: 16))
                            .foregroundStyle(.primary)
                            .placeholder(when: searchText.isEmpty) {
                                Text("Search by name or phone").foregroundColor(palette.textSecondary)
                            }
                    }
                    .padding(16)
                    .background(palette.surface)
                    .cornerRadius(30)
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
                    
                    if filteredUsers.isEmpty {
                        ContentUnavailableView {
                            Label("No Users Found", systemImage: "person.3")
                        } description: {
                            Text(searchText.isEmpty ? "No users available" : "Try a different search")
                        }
                        .foregroundStyle(.primary)
                    } else {
                        // Suggested Header
                        HStack {
                            Text(searchText.isEmpty ? "SUGGESTED" : "RESULTS")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                        
                        // List
                        ScrollView {
                            VStack(spacing: 4) {
                                ForEach(filteredUsers) { user in
                                    MemberSelectRow(
                                        name: user.fullName,
                                        handle: user.phone ?? "No phone",
                                        isSelected: selectedUserIds.contains(user.id)
                                    )
                                    .onTapGesture {
                                        if selectedUserIds.contains(user.id) {
                                            selectedUserIds.remove(user.id)
                                        } else {
                                            selectedUserIds.insert(user.id)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 8)
                        }
                    }
                }
            }
        }
        .navigationTitle("Add Members")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    Task {
                        if !selectedUserIds.isEmpty {
                            _ = await groupViewModel.addMembers(userIds: Array(selectedUserIds))
                            dismiss()
                        }
                    }
                }
                .disabled(selectedUserIds.isEmpty)
                .foregroundStyle(.primary)
            }
        }
        .task {
            await usersViewModel.fetchUsers()
        }
    }
}

struct MemberSelectRow: View {
    let name: String
    let handle: String
    let isSelected: Bool
    @Environment(\.colorScheme) private var colorScheme
    
    var initials: String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
    
    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 16) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 50, height: 50)
                .overlay(
                    Text(initials)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.primary)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(handle)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.textSecondary)
            }
            
            Spacer()
            
            ZStack {
                Circle()
                    .stroke(palette.border, lineWidth: 2)
                    .frame(width: 24, height: 24)
                
                if isSelected {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 24, height: 24)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                }
            }
        }
        .padding(16)
        .background(isSelected ? palette.surfaceAlt.opacity(0.6) : Color.clear)
        .cornerRadius(12)
    }
}

// Placeholder extension
extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content) -> some View {

        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
