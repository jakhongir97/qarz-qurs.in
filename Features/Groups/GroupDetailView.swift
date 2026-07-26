import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    private let shouldAutoLoadGroupDetails: Bool
    /// Name already known from the row/menu that opened this screen, so the
    /// title never degrades to a generic "Group" while the load is in flight.
    private let initialTitle: String?

    init(groupId: Int, initialTitle: String? = nil) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        self.shouldAutoLoadGroupDetails = true
        self.initialTitle = initialTitle
    }

    @MainActor
    init(
        groupId: Int,
        viewModel: GroupDetailViewModel,
        shouldAutoLoadGroupDetails: Bool,
        initialTitle: String? = nil
    ) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: viewModel)
        self.shouldAutoLoadGroupDetails = shouldAutoLoadGroupDetails
        self.initialTitle = initialTitle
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

    private var displayTitle: String {
        if viewModel.group == nil {
            if let initialTitle,
               !initialTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return initialTitle
            }
            // Call sites that cannot pass a title (a Home balance row, a push
            // route) still open on the real name whenever the app has seen
            // this group before.
            if let cachedTitle = GroupTitleCache.title(for: groupId) {
                return cachedTitle
            }
        }
        return profileSnapshot.title
    }

    private var isArchived: Bool {
        viewModel.group?.status == .archived
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if isInitialLoading {
                // A skeleton shaped like the loaded screen, so the wait reads
                // as "this is coming" instead of an empty, hung canvas — and
                // content arrival causes no full-page layout shift.
                GroupDetailLoadingSkeleton()
            } else {
                ScrollView {
                    GroupDetailContent(
                        groupId: groupId,
                        snapshot: profileSnapshot,
                        members: viewModel.members,
                        isRefreshing: viewModel.isLoading && viewModel.group != nil,
                        errorMessage: viewModel.errorMessage,
                        errorPayload: viewModel.errorPayload,
                        groupViewModel: viewModel,
                        onRetry: { Task { await refreshGroupDetails() } }
                    )
                }
                // Hidden indicators plus bounce-based-on-size: a short profile
                // never rubber-bands over a void it can't fill.
                .appBoundedScroll()
            }
        }
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The add action stays reachable in every state — including the
            // loading void — so the screen never renders without chrome.
            ToolbarItem(placement: .navigationBarTrailing) {
                if !isArchived {
                    NavigationLink(
                        destination: AddMembersView(groupId: groupId, groupViewModel: viewModel)
                    ) {
                        Image(systemName: "person.badge.plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            // A compound badge glyph reads flat in a single
                            // ink; hierarchical rendering gives the "+" badge
                            // its own weight.
                            .symbolRenderingMode(.hierarchical)
                    }
                    .accessibilityLabel("menu_add_members".localized)
                }
            }
        }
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
