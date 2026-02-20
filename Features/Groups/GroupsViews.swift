
import SwiftUI

struct GroupsListView: View {
    @StateObject private var viewModel = GroupsViewModel()
    @EnvironmentObject var appState: AppState
    @State private var showCreateSheet = false
    
    var body: some View {
        ZStack {
            AppColors.backgroundDark.ignoresSafeArea()
            
            if viewModel.isLoading {
                ProgressView()
                    .tint(.white)
            } else if viewModel.groups.isEmpty {
                if #available(iOS 17.0, *) {
                    ContentUnavailableView {
                        Label("no_groups_yet".localized, systemImage: "person.3.fill")
                    } description: {
                        Text("create_group_start".localized)
                    } actions: {
                        Button("create_group".localized) {
                            showCreateSheet = true
                        }
                    }
                    .foregroundStyle(.white)
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("no_groups_yet".localized)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("create_group_start".localized)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.muted)
                            .multilineTextAlignment(.center)
                        Button("create_group".localized) {
                            showCreateSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.white)
                        .foregroundStyle(.black)
                    }
                    .padding(24)
                }
            } else {
                List {
                    ForEach(viewModel.groups) { group in
                        ZStack {
                            NavigationLink(destination: GroupDetailChatView(groupId: group.id)) {
                                EmptyView()
                            }
                            .opacity(0)
                            
                            GroupRow(group: group)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("groups_title".localized)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showCreateSheet = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(.primary)
                }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            NavigationStack {
                CreateGroupView(viewModel: viewModel)
            }
        }
        .task {
            await viewModel.fetchGroups()
        }
        .refreshable {
            await viewModel.fetchGroups()
        }
    }
}

struct GroupRow: View {
    let group: AppGroup
    
    // Helper to get initials
    var initials: String {
        let words = group.title.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Avatar
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 50, height: 50)
                Text(initials)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.black)
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(group.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                
                // Description
                Text(group.description ?? "no_description".localized)
                    .font(.system(size: 14))
                    .foregroundStyle(AppColors.muted)
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Navigation chevron
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppColors.muted)
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}
