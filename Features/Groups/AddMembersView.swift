
import SwiftUI

struct AddMembersView: View {
    let groupId: Int
    @StateObject private var usersViewModel = UsersViewModel()
    @ObservedObject var groupViewModel: GroupDetailViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var selectedUserIds: Set<Int> = []
    
    var body: some View {
        NavigationStack {
            List {
                if usersViewModel.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if usersViewModel.users.isEmpty {
                    ContentUnavailableView("No Users", systemImage: "person.3", description: Text("No available users to add"))
                } else {
                    ForEach(usersViewModel.users) { user in
                        Button {
                            toggleSelection(userId: user.id)
                        } label: {
                            HStack {
                                Image(systemName: selectedUserIds.contains(user.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedUserIds.contains(user.id) ? Color.accentColor : Color.secondary)
                                
                                VStack(alignment: .leading) {
                                    if let firstName = user.firstName, let lastName = user.lastName {
                                        Text("\(firstName) \(lastName)")
                                            .foregroundStyle(Color.primary)
                                    }
                                    Text(user.phone ?? "")
                                        .font(.caption)
                                        .foregroundStyle(Color.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add Members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task {
                            let success = await groupViewModel.addMembers(userIds: Array(selectedUserIds))
                            if success {
                                dismiss()
                            }
                        }
                    }
                    .disabled(selectedUserIds.isEmpty)
                }
            }
        }
        .task {
            await usersViewModel.fetchUsers()
        }
    }
    
    private func toggleSelection(userId: Int) {
        if selectedUserIds.contains(userId) {
            selectedUserIds.remove(userId)
        } else {
            selectedUserIds.insert(userId)
        }
    }
}
