
import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @State private var showAddMembers = false
    @Environment(\.dismiss) var dismiss
    
    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
    }
    
    var body: some View {
        List {
            if let group = viewModel.group {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.tint)
                        
                        Text(group.title)
                            .font(.title2)
                            .bold()
                        
                        if let description = group.description, !description.isEmpty {
                            Text(description)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        
                        Text("\(viewModel.members.count) members")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }
                .listRowBackground(Color.clear)
                
                Section("Quick Actions") {
                    NavigationLink(destination: CreateExpenseView(groupId: groupId, viewModel: ExpensesViewModel(groupId: groupId))) {
                        Label("Add Expense", systemImage: "dollarsign.circle.fill")
                            .symbolRenderingMode(.multicolor)
                    }
                    
                    NavigationLink(destination: CreateDebtView(groupId: groupId, viewModel: DebtsViewModel(groupId: groupId))) {
                        Label("Create Debt", systemImage: "signature")
                    }
                    
                    NavigationLink(destination: BundlesListView(groupId: groupId)) {
                        Label("Expense Bundles", systemImage: "folder.fill")
                    }
                }
                
                Section("Members") {
                    ForEach(viewModel.members) { member in
                        HStack {
                            Image(systemName: "person.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.tint)
                            
                            VStack(alignment: .leading) {
                                Text("User #\(member.userId)")
                                    .font(.subheadline)
                                
                                Text(member.role.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    
                    Button {
                        showAddMembers = true
                    } label: {
                        Label("Add Members", systemImage: "person.badge.plus")
                    }
                }
                
                Section("Activity") {
                    NavigationLink(destination: ExpensesListView(groupId: groupId)) {
                        Label("Expenses", systemImage: "list.bullet.rectangle")
                    }
                    
                    NavigationLink(destination: DebtsListView(groupId: groupId)) {
                        Label("Debts", systemImage: "signature")
                    }
                }
            } else if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Group")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddMembers) {
            AddMembersView(groupId: groupId, groupViewModel: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        // Settings
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                    
                    Divider()
                    
                    Button(role: .destructive) {
                        Task {
                            if await viewModel.leaveGroup() {
                                dismiss()
                            }
                        }
                    } label: {
                        Label("Leave Group", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task {
            await viewModel.fetchGroupDetails()
        }
    }
}

struct MembersListView: View {
    let members: [GroupMember]
    
    var body: some View {
        List(members) { member in
            HStack {
                Image(systemName: "person.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                
                VStack(alignment: .leading) {
                    Text("User #\(member.userId)")
                        .font(.subheadline)
                    
                    Text(member.role.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
