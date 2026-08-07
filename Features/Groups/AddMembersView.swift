
import SwiftUI

/// Server-side directory search behind the member picker.
///
/// `GET /users` (wepay dev, app/Http/Controllers/Api/User/UsersListController.php:28-32)
/// REQUIRES `search` and validates it `min:3`, paginating at 20 with a 50 ceiling.
/// There is no "whole directory" response left to hold in memory and filter on the
/// phone — asking without a query answers 422 — so the query travels to the server
/// and this object owns the two rules that keeps that from being one request per
/// keystroke: a pause before asking, and the same 3-character floor the server
/// enforces.
@MainActor
final class AddMembersSearchViewModel: ObservableObject {
    /// Mirrors `UsersListController::MIN_SEARCH_LENGTH`, the floor for a NAME term.
    static let minimumQueryLength = 3
    /// Mirrors `UsersListController::MIN_PHONE_DIGITS`. A numeric term shorter than
    /// this is answered with `whereRaw('1 = 0')` — an empty 200 that is
    /// indistinguishable from "nobody has that number", which is how a fragment of a
    /// friend's real phone number used to come back as "No users found".
    static let minimumPhoneDigits = 7
    /// The other end of the same rule: `'search' => [… 'max:64']` (wepay dev,
    /// app/Http/Controllers/Api/User/UsersListController.php:29). A longer term is a
    /// bare Laravel validation 422 with no `code`, so the banner can only say
    /// "couldn't load people" — with the offending text still in the field and a Retry
    /// that re-sends it forever. The field stops at the ceiling instead, exactly as the
    /// group-name field stops at the backend's 120.
    ///
    /// Counted in unicode scalars, not Swift `Character`s: Laravel's `max` on a string
    /// is `mb_strlen`, and "👨‍👩‍👧" is one Character but eight scalars, so a
    /// `prefix(64)` on characters would still be refused.
    static let maximumQueryScalars = 64
    /// Mirrors `UsersListController::DEFAULT_PER_PAGE` (`MAX_PER_PAGE` is 50).
    private static let perPage = 20
    /// One request per pause in typing. Long enough that a typed name is one call,
    /// short enough that the list still feels like it is following along.
    private static let debounceNanoseconds: UInt64 = 300_000_000

    @Published private(set) var users: [User] = []
    /// `UserListResponse.total` — the controller documents it as the number of
    /// MATCHES, not the directory size. The page is capped at 20, so without this the
    /// screen would present the first 20 of an unknown number of people as if that
    /// were the whole answer.
    @Published private(set) var totalMatches = 0
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    /// The typed failure behind `errorMessage`. The sentence is a fixed one, so this
    /// is the only thing left that can tell the screen what contract §1 allows next:
    /// no Retry on a 403, a countdown rather than a button inside a 429's window.
    @Published private(set) var errorPayload: APIErrorPayload?

    private let apiClient: APIClient
    private var searchTask: Task<Void, Never>?
    /// The query the latest request belongs to, so a slow earlier response cannot
    /// overwrite the results of the query the person is actually looking at.
    private var lastRequestedQuery = ""

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }

    static func meetsMinimumLength(_ rawQuery: String) -> Bool {
        rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).count >= minimumQueryLength
    }

    /// Whole characters are dropped, never scalars, so a flag or a ZWJ sequence cannot
    /// truncate into a fragment.
    static func clampedQuery(_ rawQuery: String) -> String {
        var clamped = rawQuery
        while clamped.unicodeScalars.count > maximumQueryScalars, !clamped.isEmpty {
            clamped.removeLast()
        }
        return clamped
    }

    /// The punctuation a typed phone number carries. Stripped before the digits test
    /// so the classification here matches the controller's own: it strips `\D` and
    /// compares, so "90-12" must be a number on both sides or the two disagree.
    private static let phoneSeparators: Set<Character> = [" ", "+", "-", "(", ")"]

    /// True when the term is a phone number rather than a name — i.e. once the
    /// separators are removed nothing but digits is left.
    static func isNumericQuery(_ rawQuery: String) -> Bool {
        let stripped = rawQuery
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .filter { !phoneSeparators.contains($0) }
        guard !stripped.isEmpty else { return false }
        return stripped.allSatisfy { $0.isASCII && $0.isNumber }
    }

    static func digitCount(_ rawQuery: String) -> Int {
        rawQuery.filter { $0.isASCII && $0.isNumber }.count
    }

    /// Both of the server's floors in one place: 3 characters for a name, 7 digits
    /// for a number. A term under either one is never sent, because the answer would
    /// be an empty 200 that the screen can only render as "no such person".
    static func isSearchable(_ rawQuery: String) -> Bool {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if isNumericQuery(query) {
            return digitCount(query) >= minimumPhoneDigits
        }
        return query.count >= minimumQueryLength
    }

    func search(_ rawQuery: String) {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        searchTask?.cancel()

        guard Self.isSearchable(query) else {
            // Below the server's floor there is nothing to ask for, and the stale
            // results of a longer query must not stay on screen pretending to answer
            // the shorter one.
            lastRequestedQuery = ""
            users = []
            totalMatches = 0
            isLoading = false
            errorMessage = nil
            errorPayload = nil
            return
        }

        lastRequestedQuery = query
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        searchTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.debounceNanoseconds)
            guard !Task.isCancelled else { return }
            await self?.performSearch(query)
        }
    }

    /// Re-runs the query the banner is complaining about. A failed search must not
    /// read as "there is nobody by that name".
    func retry() {
        guard !lastRequestedQuery.isEmpty else { return }
        search(lastRequestedQuery)
    }

    private func performSearch(_ query: String) async {
        do {
            let response: UserListResponse = try await apiClient.request(
                .users(search: query, page: 1, perPage: Self.perPage)
            )
            guard !Task.isCancelled, query == lastRequestedQuery else { return }
            users = response.data
            totalMatches = response.total
            isLoading = false
        } catch {
            guard !Task.isCancelled, query == lastRequestedQuery else { return }
            users = []
            totalMatches = 0
            errorMessage = "error_load_users".localized
            errorPayload = APIErrorPayload.from(error)
            isLoading = false
        }
    }
}

struct AddMembersView: View {
    let groupId: Int
    @StateObject private var groupViewModel: GroupDetailViewModel
    @StateObject private var searchViewModel = AddMembersSearchViewModel()
    @Environment(\.dismiss) var dismiss
    @State private var addOutcome: AddMembersOutcome?
    @Environment(\.colorScheme) private var colorScheme

    /// What the batch answered, in one alert. `finishesFlow` separates "nobody was
    /// added, stay here with the selection intact" from "some of them did land, so
    /// acknowledging returns to the group".
    struct AddMembersOutcome: Identifiable {
        let id = UUID()
        /// A partial batch is not a failed one: heading "3 added, 2 refused" with
        /// "That didn't go through" contradicts the group the user is about to be
        /// returned to, which really did gain three members.
        let title: String
        let message: String
        let finishesFlow: Bool
    }

    /// Set when this screen continues another flow (creating a group). Going
    /// "back" would return to a form whose group already exists, so the
    /// continuation owns the exit instead.
    private let onFinish: (() -> Void)?

    @State private var searchText = ""
    @State private var selectedUserIds: Set<Int> = []
    /// The people behind `selectedUserIds`, kept because `searchViewModel.users` holds
    /// only the LATEST query's results: a person ticked under an earlier name would
    /// otherwise have no row on screen (unremovable) and no name in the failure alert.
    @State private var selectedUsers: [Int: User] = [:]

    @MainActor
    init(groupId: Int, groupViewModel: GroupDetailViewModel) {
        self.groupId = groupId
        _groupViewModel = StateObject(wrappedValue: groupViewModel)
        self.onFinish = nil
    }

    /// Standalone entry, straight after the group was created: the screen
    /// loads the freshly created group itself.
    init(groupId: Int, onFinish: @escaping () -> Void) {
        self.groupId = groupId
        _groupViewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        self.onFinish = onFinish
    }

    /// Everyone who has a `group_members` row, whatever its status.
    ///
    /// Deliberately status-BLIND. `AddGroupMemberAction` looks a candidate up with
    /// `GroupMember::query()->where('group_id', …)->whereIn('user_id', …)`
    /// (AddGroupMemberAction.php:64-69) and applies no status filter at all, so a
    /// person who LEFT still counts as an existing member and comes back as
    /// `group.member_already_exists`. Offering them as addable — which the old
    /// `.active || .invited` filter did — only manufactures a refusal the person
    /// cannot act on.
    private var existingMemberIds: Set<Int> {
        Set(groupViewModel.members.map(\.userId))
    }

    /// The same status-blind set, carrying each person's status so the row can name it.
    ///
    /// The set decides who the server will refuse; the STATUS decides what the row is
    /// allowed to say about them. "In group" over someone who left is simply untrue,
    /// and it disagrees with the group profile one screen away, which counts only
    /// active and invited people. Where a person somehow owns two rows, the present
    /// one wins, so an active member is never labelled as departed.
    /// The value is itself optional: a member whose wire status this build does
    /// not know (handoff §19.1) still has a row — the server will refuse to add
    /// them — but their pill may not claim a specific state.
    private var existingMemberStatusByUserId: [Int: MemberStatus?] {
        Dictionary(
            groupViewModel.members.map { ($0.userId, $0.status) },
            uniquingKeysWith: { lhs, rhs in
                // A live membership always wins; between the rest, a KNOWN
                // state beats an unknown one — nil falling out of this merge
                // would put the default "In group" pill on someone whose only
                // known status is departed, exactly the specific-state claim
                // the doc comment above forbids.
                if lhs == .active || lhs == .invited { return lhs }
                return rhs ?? lhs
            }
        )
    }

    /// The pill on a row the server will refuse, in the same words the group profile's
    /// member list uses for the same person.
    private static func membershipLabel(for status: MemberStatus) -> String {
        switch status {
        case .active, .invited:
            return "label_included".localized
        case .left:
            return "status_left".localized
        case .removed:
            return "status_removed".localized
        }
    }

    private var addableSelectedUserIds: Set<Int> {
        selectedUserIds.subtracting(existingMemberIds)
    }

    /// The trimmed query is below the server's floor, so no request was made and
    /// "no users found" would be a claim about a search that never happened.
    private var isQueryTooShort: Bool {
        !AddMembersSearchViewModel.isSearchable(searchText)
    }

    /// A number under the phone floor needs its own sentence: telling somebody who is
    /// typing digits to "type at least 3 characters" is advice they have already
    /// followed, and the empty result they used to get read as "your friend is not on
    /// the app".
    private var isPhoneQueryTooShort: Bool {
        AddMembersSearchViewModel.isNumericQuery(searchText)
            && AddMembersSearchViewModel.digitCount(searchText) < AddMembersSearchViewModel.minimumPhoneDigits
    }

    /// The people ticked so far, including those found under an earlier query, minus
    /// anyone the group already has a row for — the same subtraction the CTA count and
    /// the submitted batch make, so the chips can never disagree with the button.
    private var selectedChipUsers: [User] {
        addableSelectedUserIds
            .compactMap { selectedUsers[$0] }
            .sorted { $0.id < $1.id }
    }

    /// Whatever the last search returned. There is no client-side filter left: the
    /// old one narrowed a full-directory response that `GET /users` no longer serves.
    private var results: [User] {
        searchViewModel.users
    }


    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)

                        TextField(
                            "",
                            text: $searchText,
                            prompt: Text("placeholder_search_members".localized).foregroundColor(palette.textSecondary)
                        )
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        // A search box narrows a list; it must never mutate the
                        // query with autocapitalization the way a name field would.
                        .textInputAutocapitalization(.never)

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)
                                    // A ~20pt glyph is a mis-tap into the text
                                    // field; the clear control gets the full
                                    // minimum target like every other button.
                                    .appMinimumHitTarget(44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("accessibility_clear_search".localized)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .chatCardStyle(cornerRadius: AppRadius.small)

                    HStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.primary)

                        // Counts everyone the backend will refuse as a duplicate,
                        // which — see `existingMemberIds` — includes people who
                        // have left. The sentence is therefore status-neutral: it
                        // must keep matching the set the server refuses, and the
                        // disabled rows below it, rather than claiming a membership
                        // number the group profile would contradict.
                        Text(String(format: "label_already_in_group".localized, existingMemberIds.count))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                            // The contextual count yields first: it truncates so
                            // the selection pill keeps its full text on one line.
                            .lineLimit(1)

                        Spacer(minLength: AppSpacing.small)

                        Text(String(format: "label_selected_count".localized, addableSelectedUserIds.count))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .numericMoney(addableSelectedUserIds.count)
                            // The pill never letter-stacks inside its capsule
                            // when both localized counts fight for a narrow row.
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .layoutPriority(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.surfaceAlt)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
                            )
                    }
                    .padding(12)
                    .chatCardStyle(cornerRadius: AppRadius.small)

                    selectionChips

                    if isQueryTooShort {
                        // First branch on purpose: nothing was requested, so neither
                        // a spinner nor "no users found" would be true. The screen
                        // states the rule the server enforces
                        // (MIN_SEARCH_LENGTH = 3, MIN_PHONE_DIGITS = 7) rather than
                        // letting the person discover it from an empty list.
                        AppEmptyState(
                            systemImage: "magnifyingglass",
                            title: isPhoneQueryTooShort
                                ? "subtitle_search_phone_min_digits".localized
                                : String(
                                    format: "subtitle_search_min_characters".localized,
                                    AddMembersSearchViewModel.minimumQueryLength
                                )
                        )
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    } else if searchViewModel.isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(.primary)
                            Text("loading_users".localized)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    } else if let loadError = searchViewModel.errorMessage, !loadError.isEmpty {
                        // A failed /users request must never read as "you have
                        // nobody to add"; recovery is offered in place.
                        AppErrorBanner(
                            message: loadError,
                            onRetry: { searchViewModel.retry() },
                            serverError: searchViewModel.errorPayload
                        )
                    } else if results.isEmpty {
                        AppEmptyState(
                            systemImage: "person.2.slash",
                            title: "label_no_users_found".localized,
                            // Not the shared "try another keyword" line: this search is
                            // the SERVER's, and its two rules (name matched by prefix
                            // only, phone matched in full) are the difference between a
                            // real miss and a query that could never have matched.
                            // BalanceListView and Contacts filter locally and keep the
                            // generic sentence.
                            subtitle: "subtitle_search_directory_hint".localized
                        )
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    } else {
                        // Resolved once for the whole list rather than per row, so
                        // rendering a page of results stays one pass over `members`.
                        let memberStatuses = existingMemberStatusByUserId

                        // One card, one divider inset: the picker reads as a
                        // single list, like the expense participant picker,
                        // instead of a stack of per-person cards.
                        LazyVStack(spacing: 0) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, user in
                                let memberStatus = memberStatuses[user.id]
                                let isAlreadyMember = memberStatus != nil
                                // The live /users search matches `display_name`, so the
                                // row has to print it too: matching on the chosen name
                                // and rendering the MyID legal name made the result look
                                // like a stranger the searcher never typed.
                                let displayName = user.resolvedDisplayName.isEmpty
                                    ? "user_default_name".localized
                                    : user.resolvedDisplayName
                                // …and the legal name still has to be reachable here,
                                // because this picker is currently the ONLY surface that
                                // shows chosen names: GET /groups/{id}/members maps
                                // `full_name` off the legal-name accessor and never sends
                                // `display_name`, so the person added as "Yulduz" will
                                // appear under their passport name in the member list and
                                // in every bubble. Both names on one row let the searcher
                                // reconcile the two instead of doubting the match.
                                let legalName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                                let secondaryName = legalName.isEmpty || legalName == displayName
                                    ? nil
                                    : String(format: "member_picker_legal_name".localized, legalName)

                                let isSelected = selectedUserIds.contains(user.id)

                                // A real Button gives VoiceOver the button
                                // trait and announces select/deselect; a bare
                                // tap gesture exposes neither, which is a
                                // money-correctness risk when this selection
                                // feeds a split.
                                Button {
                                    if isSelected {
                                        selectedUserIds.remove(user.id)
                                        selectedUsers[user.id] = nil
                                    } else {
                                        selectedUserIds.insert(user.id)
                                        // The person travels with the id: the next
                                        // query replaces `results`, and the chip and
                                        // the failure line still have to name them.
                                        selectedUsers[user.id] = user
                                    }
                                    // Selecting a person here feeds a money
                                    // split; a light tick confirms the toggle
                                    // the way the participant picker does.
                                    AppHaptics.selection()
                                } label: {
                                    MemberSelectRow(
                                        name: displayName,
                                        handle: user.phone ?? "label_no_phone".localized,
                                        isSelected: isSelected,
                                        isAlreadyMember: isAlreadyMember,
                                        secondaryName: secondaryName,
                                        // Outer optional = "has a member row";
                                        // inner nil = a status this build does
                                        // not know, which gets the generic
                                        // included pill, never a named state.
                                        membershipLabel: memberStatus.flatMap { $0.map(Self.membershipLabel(for:)) }
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(isAlreadyMember)
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])

                                if index < results.count - 1 {
                                    AppRowSeparator(
                                        leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                                    )
                                }
                            }

                            // The request is one page of 20 and there is no way to
                            // reach page 2 from here, so when the server reports more
                            // matches than are on screen the list has to say it is a
                            // slice. Gated on strictly-greater, so it never reads
                            // "20 of 20".
                            if searchViewModel.totalMatches > results.count {
                                AppRowSeparator(
                                    leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                                )

                                Text(
                                    String(
                                        format: "label_search_showing_count".localized,
                                        results.count,
                                        searchViewModel.totalMatches
                                    )
                                )
                                .font(.caption)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, AppSpacing.medium)
                                .padding(.vertical, AppSpacing.small)
                            }
                        }
                        .padding(.vertical, AppSpacing.xSmall)
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    }
                }
                .appScreenGutter(top: true)
                // `safeAreaInset` below already reserves room for the pinned
                // button; a second hardcoded 100pt left a dead void under the
                // last row.
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
            // Scrolling the picker should let go of the keyboard immediately, so
            // the search field never covers the very rows the query surfaced.
            .scrollDismissesKeyboard(.immediately)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                Task {
                    let newUserIds = Array(addableSelectedUserIds)
                    guard !newUserIds.isEmpty else { return }

                    // Keep the sheet and its selections when the request
                    // fails; a silent dismiss reads as success.
                    let addedSomebody = await groupViewModel.addMembers(userIds: newUserIds)
                    let failures = groupViewModel.lastAddMemberFailures

                    if addedSomebody {
                        AppHaptics.success()
                        guard !failures.isEmpty else {
                            finish()
                            return
                        }
                        // Partial batch: the 200 carried per-row refusals beside the
                        // rows that landed. Those people are NOT in the group, and
                        // dismissing on the success half would be the only signal
                        // they were ever mentioned.
                        addOutcome = AddMembersOutcome(
                            title: "add_members_partial_title".localized,
                            message: failureMessage(for: failures),
                            finishesFlow: true
                        )
                    } else {
                        AppHaptics.error()
                        addOutcome = AddMembersOutcome(
                            title: "action_failed_title".localized,
                            message: failures.isEmpty
                                ? (groupViewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage)
                                : failureMessage(for: failures),
                            finishesFlow: false
                        )
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    // A bare spinner on the inverse pill reads as a blank, dead
                    // button; the label stays beside it so the pending state
                    // still describes itself, matching Create Group/Bundle.
                    if groupViewModel.isLoading {
                        ProgressView()
                            .tint(AppColors.onPrimary)
                    }
                    // The primary CTA carries a label only — no decorative
                    // glyph — like every other screen's primary action.
                    Text(addableSelectedUserIds.isEmpty
                         ? "button_select_members".localized
                         : GroupCountCopy.addMembers(addableSelectedUserIds.count))
                        .font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: groupViewModel.isLoading))
            .padding(.horizontal, AppSpacing.screenGutter)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.background)
            .disabled(addableSelectedUserIds.isEmpty || groupViewModel.isLoading)
        }
        .navigationTitle("title_add_members".localized)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(onFinish != nil)
        // Pushed inside a tab's NavigationStack with a bare search TextField:
        // popping while the field holds first responder is the known way the
        // tab bar's restore is lost (see EditNameView's twin guard).
        .onDisappear { dismissKeyboard() }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // The continuation from group creation owns the only exit:
                // "back" would return to a form whose group already exists.
                if onFinish != nil {
                    Button("button_skip_for_now".localized) { finish() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .alert(
            // The outcome carries its own heading: a batch in which somebody DID join
            // is not announced as a failure.
            addOutcome?.title ?? "action_failed_title".localized,
            isPresented: Binding(
                get: { addOutcome != nil },
                set: { if !$0 { addOutcome = nil } }
            ),
            presenting: addOutcome
        ) { outcome in
            Button("ok".localized, role: .cancel) {
                // This alert is the whole report on the batch. The shared error slot on
                // the group view model is cleared with it so the chat screen behind the
                // picker does not go on showing an add-members failure as a banner over
                // the money timeline.
                groupViewModel.clearError()
                // Acknowledging a partial batch leaves the picker, since the people
                // who did join are already in the group behind it.
                if outcome.finishesFlow {
                    finish()
                }
            }
        } message: { outcome in
            Text(outcome.message)
        }
        .onChange(of: searchText) { newValue in
            // The ceiling is enforced before the request, not after the 422: writing
            // the clamped text back re-enters this handler, and the search below then
            // runs on a query the server can actually answer. Paste comes through here
            // too, which is the only way this limit is ever reached.
            let clamped = AddMembersSearchViewModel.clampedQuery(newValue)
            guard clamped == newValue else {
                searchText = clamped
                return
            }
            // The whole directory is no longer fetchable, so the query — not the
            // screen appearing — is what triggers a request. The debounce and the
            // 3-character floor live in the search model.
            searchViewModel.search(newValue)
        }
        .task {
            // A standalone entry arrives without a member list; without it
            // everyone looks addable, including people already in the group.
            guard groupViewModel.members.isEmpty else { return }
            await groupViewModel.fetchGroupDetails()
        }
    }

    /// Every pending pick, including the ones found under an earlier query.
    ///
    /// Without this the CTA could read "Add 3 members" beside a single visible row and
    /// a mis-tap could only be undone by remembering and retyping the person's name.
    /// The chips are built from `addableSelectedUserIds`, the same set the button
    /// counts and the batch submits, so what is visible and what is claimed cannot
    /// disagree.
    @ViewBuilder
    private var selectionChips: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        if !selectedChipUsers.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: AppSpacing.small) {
                    ForEach(selectedChipUsers) { user in
                        let name = user.resolvedDisplayName.isEmpty
                            ? "user_default_name".localized
                            : user.resolvedDisplayName

                        Button {
                            selectedUserIds.remove(user.id)
                            selectedUsers[user.id] = nil
                            AppHaptics.selection()
                        } label: {
                            HStack(spacing: 6) {
                                Text(name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .padding(.horizontal, AppSpacing.small)
                            .padding(.vertical, 8)
                            .background(palette.surfaceAlt, in: Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
                            )
                            // The capsule is shorter than 44pt by design; the tap
                            // target around it is not.
                            .appMinimumHitTarget(44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(format: "a11y_remove_selected_member".localized, name))
                    }
                }
                // Room for the stroked capsules, which would otherwise be clipped by
                // the scroll view's own bounds.
                .padding(2)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Turns the batch's `failed[]` rows into one readable block.
    ///
    /// Every reason is localized off the row's machine `code` through
    /// `ErrorMessageResolver` — the same table the thrown-error path uses — and never
    /// off `message`, which is the server's English prose (contract §1). The name is
    /// prefixed when this screen knows it, because "already a group member" without a
    /// name is unactionable in a batch of five. Identical lines collapse.
    private func failureMessage(for failures: [FailedMember]) -> String {
        var namesById: [Int: String] = [:]
        // The people actually ticked, first: `results` holds only the latest query, and
        // the `members` pass below can only name someone who already has a member row
        // (which resolves `group.member_already_exists` but nothing else). Codes like
        // user-not-found on a person picked three searches ago were the nameless ones.
        for user in selectedUsers.values {
            let name = user.resolvedDisplayName
            if !name.isEmpty {
                namesById[user.id] = name
            }
        }
        for user in results where namesById[user.id] == nil {
            // The same name the row the user actually ticked was labelled with; echoing
            // the legal name back in the failure alert would name a person they never
            // saw on this screen.
            let name = user.resolvedDisplayName
            if !name.isEmpty {
                namesById[user.id] = name
            }
        }
        for member in groupViewModel.members where namesById[member.userId] == nil {
            if let name = member.resolvedFullName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !name.isEmpty {
                namesById[member.userId] = name
            }
        }

        var lines: [String] = []
        for failure in failures {
            let reason = ErrorMessageResolver.readableMessage(forServerCode: failure.code)
            let line = namesById[failure.userId].map { "\($0): \(reason)" } ?? reason
            if !lines.contains(line) {
                lines.append(line)
            }
        }
        return lines.isEmpty ? ErrorMessageResolver.fallbackMessage : lines.joined(separator: "\n")
    }

    private func finish() {
        if let onFinish {
            onFinish()
        } else {
            dismiss()
        }
    }
}

struct MemberSelectRow: View {
    let name: String
    let handle: String
    let isSelected: Bool
    let isAlreadyMember: Bool
    /// A second identity line, used where one person legitimately has two names the
    /// reader has to reconcile (chosen name matched by search vs. the MyID legal name).
    /// Nil everywhere else, so the row keeps its two-line anatomy by default.
    var secondaryName: String? = nil
    /// What the `isAlreadyMember` pill says. Nil keeps the default "In group"; the
    /// group picker passes the person's real membership status, because someone who
    /// LEFT is still refused by the server and still lands on this branch, and
    /// labelling them "In group" contradicts the group's own member list.
    var membershipLabel: String? = nil
    @Environment(\.colorScheme) private var colorScheme
    /// The mark has to grow with the row it sits beside, exactly as `AppSelectionGlyph`
    /// does for the app's other pickers: the checkmark inside is `.caption`, so at AX
    /// sizes it grew straight past a frozen 22pt disc.
    @ScaledMetric(relativeTo: .body) private var selectionMarkSize: CGFloat = 22

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        // Same anatomy as the expense participant picker — 44pt avatar, a
        // text-scaled indicator, Dynamic Type — so picking people looks the same
        // wherever the app asks for it.
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: name)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let secondaryName, !secondaryName.isEmpty {
                    Text(secondaryName)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
                Text(handle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            // The person's identity holds the width; the trailing pill
            // truncates instead of squeezing a long name into stacked letters.
            .layoutPriority(1)

            Spacer(minLength: AppSpacing.small)

            if isAlreadyMember {
                Text(membershipLabel ?? "label_included".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
                    // The status pill stays on one line inside its capsule.
                    .lineLimit(1)
                    .padding(.horizontal, AppSpacing.small)
                    .padding(.vertical, 5)
                    .background(palette.surfaceAlt, in: Capsule())
            } else {
                // Selection state is announced via the row's .isSelected
                // trait; the drawn indicator is purely decorative.
                ZStack {
                    // The unselected ring must clear the 3:1 non-text contrast
                    // minimum; the hairline border token all but vanishes.
                    Circle()
                        .stroke(Color.primary.opacity(0.45), lineWidth: 2)
                        .frame(width: selectionMarkSize, height: selectionMarkSize)

                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: selectionMarkSize, height: selectionMarkSize)

                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
        .frame(minHeight: 44)
        // A tinted fill alone is a weak signal for a choice that changes who
        // owes money; the selected row is also outlined in the accent.
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                            .stroke(AppColors.primary, lineWidth: 2)
                    )
                    .padding(.horizontal, AppSpacing.xSmall)
            }
        }
        .opacity(isAlreadyMember ? 0.55 : 1)
        .contentShape(Rectangle())
    }
}
