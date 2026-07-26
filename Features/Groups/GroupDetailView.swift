import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @EnvironmentObject private var appState: AppState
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

    /// Adding members is OWNER-ONLY on the server.
    ///
    /// `AddGroupMemberController` authorizes with the `archive` ability
    /// (wepay dev, app/Http/Controllers/Api/GroupMembers/AddGroupMemberController.php:25),
    /// and `GroupPolicy::archive` is `owner_id === user->id && status === ACTIVE`
    /// (app/Http/Policies/GroupPolicy.php:23-27). The 403 that policy raises is
    /// Laravel's own, so it carries no `code` — `ErrorMessageResolver` has nothing to
    /// key off and the refusal renders as "check your connection". A member who is not
    /// the owner is therefore never offered the entry point at all.
    ///
    /// The group snapshot is authoritative; the members list is the fallback for the
    /// window before it lands. `AppGroup.ownerId` decodes to 0 when the payload omits
    /// it, so 0 is treated as "unknown", never as a match.
    private var isOwner: Bool {
        guard let currentUserId = appState.currentUser?.id else { return false }
        if let ownerId = viewModel.group?.ownerId, ownerId > 0 {
            return ownerId == currentUserId
        }
        return viewModel.members.contains { $0.userId == currentUserId && $0.role == .owner }
    }

    /// The same gate the server applies: owner, on a group that is still active.
    private var canAddMembers: Bool {
        !isArchived && isOwner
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
                        canAddMembers: canAddMembers,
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
            // The add action stays reachable in every state the OWNER can use it
            // in — including the loading void — so the screen never renders
            // without chrome. See `canAddMembers` for why non-owners never see it.
            ToolbarItem(placement: .navigationBarTrailing) {
                if canAddMembers {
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
