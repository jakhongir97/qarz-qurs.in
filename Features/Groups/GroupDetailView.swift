import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @Environment(\.colorScheme) private var colorScheme
    private let shouldAutoLoadGroupDetails: Bool

    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        self.shouldAutoLoadGroupDetails = true
    }

    @MainActor
    init(groupId: Int, viewModel: GroupDetailViewModel, shouldAutoLoadGroupDetails: Bool) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: viewModel)
        self.shouldAutoLoadGroupDetails = shouldAutoLoadGroupDetails
    }

    private var isInitialLoading: Bool {
        viewModel.isLoading && viewModel.group == nil
    }

    private var profileSnapshot: GroupProfileSnapshot {
        GroupProfileSnapshot.make(
            group: viewModel.group,
            members: viewModel.members,
            expenses: viewModel.expenses,
            debts: viewModel.debts,
            bundles: viewModel.bundles
        )
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if isInitialLoading {
                ProgressView()
                    .tint(.primary)
            } else {
                ScrollView(showsIndicators: false) {
                    GroupDetailContent(
                        snapshot: profileSnapshot,
                        members: viewModel.members,
                        isRefreshing: viewModel.isLoading && viewModel.group != nil,
                        errorMessage: viewModel.errorMessage
                    )
                }
            }
        }
        .navigationTitle("label_group_profile".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            await loadGroupDetailsIfNeeded()
        }
        .refreshable {
            await refreshGroupDetails()
        }
    }

    private func loadGroupDetailsIfNeeded() async {
        guard shouldAutoLoadGroupDetails else { return }
        await refreshGroupDetails()
    }

    private func refreshGroupDetails() async {
        await viewModel.fetchGroupDetails()
    }
}
