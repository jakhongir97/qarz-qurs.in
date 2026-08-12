import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    /// Opens (or re-opens) a 1:1 with a member of this group.
    ///
    /// There was no route at all from a group member to a direct chat, while the
    /// group debt form instructed people to "open a direct chat with them" and the
    /// app's only pair-creation entry point lived in Profile → Contacts and
    /// accepted a matched phonebook contact only. Members joined by directory
    /// phone search were therefore unreachable, and the instruction was impossible
    /// to follow. `POST /pairs/with/{user}` (routes/api.php:226) takes any user id.
    @StateObject private var pairsViewModel = PairsViewModel()
    @EnvironmentObject private var appState: AppState
    @State private var openingPairMemberId: Int?
    @State private var pairErrorMemberId: Int?
    @State private var pairErrorMessage: String?
    @State private var selectedPairId: Int?
    @State private var showPairChat = false
    /// §11.4 group manage.
    @State private var showRenamePrompt = false
    @State private var renameDraft = ""
    @State private var removeCandidate: GroupMember?
    @State private var removeErrorMemberId: Int?
    @State private var removeErrorMessage: String?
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

    /// §11.4's gate (backend §9.3): owner or admin, active group. Fails closed
    /// when the viewer's row is unknown, and closed outright while the manage
    /// routes are undeployed — `GroupDetailViewModel.manageRoutesAreDeployed`
    /// keeps `manageIsUnavailable` true, so nothing here renders against a
    /// server that can only answer 404/405.
    private var canManageGroup: Bool {
        guard !isArchived, !viewModel.manageIsUnavailable else { return false }
        if isOwner { return true }
        guard let currentUserId = appState.currentUser?.id else { return false }
        return viewModel.members.contains {
            $0.userId == currentUserId && $0.role == .admin
        }
    }

    /// No identity gate on either of these, unlike every create-money entry
    /// point on this screen. A group's title is not a money fact and neither is
    /// its roster — the server refuses a removal that would strand an
    /// obligation (409 `group.member_has_obligations`), which is the only place
    /// money enters. Raising the MyID passport/DOB/face sheet to edit a group
    /// name is the exact over-collection Apple refused the build for, and it
    /// also swallowed the request: the gate answered first, so the call that
    /// would have proved the route missing was never sent.
    private func performRename() {
        let name = renameDraft
        Task {
            if await viewModel.renameGroup(to: name) {
                AppHaptics.success()
            } else {
                AppHaptics.error()
            }
        }
    }

    private func performRemoval(of member: GroupMember) {
        Task {
            removeErrorMemberId = nil
            removeErrorMessage = nil
            switch await viewModel.removeMember(userId: member.userId) {
            case .removed:
                AppHaptics.success()
            case .refused(let explanation):
                // The 409 is an answer, rendered calmly under the row it
                // answers.
                AppHaptics.warning()
                removeErrorMemberId = member.userId
                removeErrorMessage = explanation
            case .failed(let message):
                // A failure is a failure — never dressed in the calm
                // explanation slot.
                AppHaptics.error()
                viewModel.errorMessage = message
            }
        }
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
                    VStack(spacing: 0) {
                        GroupDetailContent(
                            groupId: groupId,
                            snapshot: profileSnapshot,
                            members: viewModel.members,
                            isRefreshing: viewModel.isLoading && viewModel.group != nil,
                            errorMessage: viewModel.errorMessage,
                            errorPayload: viewModel.errorPayload,
                            canAddMembers: canAddMembers,
                            groupViewModel: viewModel,
                            onRetry: { Task { await refreshGroupDetails() } },
                            currentUserId: appState.currentUser?.id,
                            openingPairMemberId: openingPairMemberId,
                            pairErrorMemberId: pairErrorMemberId,
                            pairErrorMessage: pairErrorMessage,
                            onSelectMember: openPairChat,
                            canManageGroup: canManageGroup,
                            onRename: {
                                // Never prefill the moderation MASK: an admin
                                // who blocked the owner sees "Guruh #12" as
                                // the title, and confirming a prefilled mask
                                // would write the placeholder back as the real
                                // name for every member.
                                let current = profileSnapshot.title
                                let isMasked = current == BlockedContentMasking
                                    .blockedGroupTitle(id: viewModel.groupId)
                                    || current == BlockedContentMasking.placeholder
                                renameDraft = isMasked ? "" : current
                                showRenamePrompt = true
                            },
                            onRemoveMember: { member in
                                removeCandidate = member
                            },
                            removeErrorMemberId: removeErrorMemberId,
                            removeErrorMessage: removeErrorMessage
                        )

                        // The visible flag for the one string in a group that
                        // one member typed and every other member must read: its
                        // name. `ReportableType.group` has existed since the 1.2
                        // remediation, and `Group.swift`'s masking note even
                        // names Report as the recourse against a hostile title —
                        // but no screen ever raised it, so the recourse did not
                        // exist. It sits on the info screen exactly where the
                        // pair thread keeps its person-level report
                        // (`PairUserInfoView.safetyCard`), and it is withheld
                        // from the OWNER: the title is their own words, so their
                        // report could only be about someone else's — the same
                        // rule that keeps a member row from offering a 1:1 with
                        // yourself (`GroupProfileMemberRow`'s `onTap` gate).
                        // Gated on the loaded snapshot so ownership is decided
                        // before the control shows, never after.
                        if let group = viewModel.group, !isOwner {
                            ReportContentButton(
                                target: ReportContentTarget(
                                    reportableType: .group,
                                    reportableId: groupId,
                                    context: .group,
                                    subject: group.title
                                ),
                                title: "report_group_action".localized
                            )
                            .appScreenGutter()
                            .padding(.bottom, AppSpacing.xxLarge)
                        }
                    }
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
        .navigationDestination(isPresented: $showPairChat) {
            if let pairId = selectedPairId {
                PairChatView(pairId: pairId)
            } else {
                EmptyView()
            }
        }
        .task {
            await loadGroupDetailsIfNeeded()
        }
        .alert("group_rename_title".localized, isPresented: $showRenamePrompt) {
            TextField("group_rename_prompt".localized, text: $renameDraft)
            Button("group_rename_action".localized) { performRename() }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("group_rename_message".localized)
        }
        .confirmationDialog(
            "group_remove_member_title".localized,
            isPresented: Binding(
                get: { removeCandidate != nil },
                set: { if !$0 { removeCandidate = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("group_remove_member_action".localized, role: .destructive) {
                if let member = removeCandidate {
                    performRemoval(of: member)
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("group_remove_member_message".localized)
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

    private func openPairChat(with member: GroupMember) {
        // Same gate every other create-money entry point already applies, so the
        // new route cannot become a way around it.
        appState.performAfterIdentityVerification {
            createPairChat(with: member)
        }
    }

    private func createPairChat(with member: GroupMember) {
        Task {
            openingPairMemberId = member.userId
            pairErrorMessage = nil
            pairErrorMemberId = nil
            let pair = await pairsViewModel.createPair(with: member.userId)
            openingPairMemberId = nil

            guard let pair else {
                AppHaptics.error()
                pairErrorMessage = pairsViewModel.errorMessage.flatMap { $0.isEmpty ? nil : $0 }
                    ?? ErrorMessageResolver.fallbackMessage
                pairErrorMemberId = member.userId
                return
            }

            selectedPairId = pair.id
            showPairChat = true
        }
    }
}
