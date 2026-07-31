
import Foundation
import SwiftUI

@MainActor
class UsersViewModel: ObservableObject {
    @Published var users: [User] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`. The sentence is deliberately a
    /// fixed one ("could not load people"), so it is the only thing left that can
    /// tell a screen what contract §1 allows next: no Retry on a 403, a countdown
    /// on a 429 instead of a button that only earns a second refusal.
    @Published private(set) var errorPayload: APIErrorPayload?
    private let apiClient: APIClient

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }
    
    /// `search` is required because the server requires it: `UsersListController`
    /// validates `['required','string','min:3','max:64']`, so the directory sweep
    /// this used to perform (`GET /users` with no query) 422'd every single time.
    /// Keeping the argument non-defaulted is the point — the type system now
    /// refuses the call the backend would reject.
    func fetchUsers(search: String) async {
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            let response: UserListResponse = try await apiClient.request(.users(search: search))
            users = response.data
            isLoading = false
        } catch {
            errorMessage = "error_load_users".localized
            errorPayload = APIErrorPayload.from(error)
            isLoading = false
        }
    }
}

/// Reach a registered person who is not saved in your iOS phonebook.
///
/// Until this screen existed `GET /users?search=` was wired to exactly one place,
/// the group member picker (`AddMembersView`), and Contacts offered no directory
/// lookup at all — its search field only filters the rows already loaded, and its
/// only pair-creation entry point requires a matched, MyID-verified phonebook
/// link. So anyone met through the app, through a group, or on a number never
/// saved was unreachable for a 1:1 debt, and inviting their number answered "this
/// person already has an account. Add them from your contacts" — an instruction
/// that could not be followed without leaving the app to edit the phonebook.
///
/// The search itself is `AddMembersSearchViewModel`, not the `UsersViewModel`
/// above: it already implements the two floors the server enforces (3 characters
/// for a name, 7 digits for a number — below either, `UsersListController` answers
/// an empty 200 that reads as "your friend is not on the app"), the 64-character
/// ceiling, a typing debounce and the out-of-order-response guard.
struct FindPeopleView: View {
    /// Seeds the field with the number a refusal was about, so it is not retyped.
    var initialQuery: String = ""
    /// Handed the id of the pair that was opened. The caller decides where the
    /// chat is presented — Contacts already owns that decision (it hands off to
    /// the Chats tab rather than pushing a second live copy of one conversation).
    let onOpenPair: (Int) -> Void

    @StateObject private var searchViewModel = AddMembersSearchViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchText = ""
    @State private var openingUserId: Int?
    @State private var pairErrorUserId: Int?
    @State private var pairErrorMessage: String?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// Below the server's floor nothing was requested, so "no users found" would
    /// be a claim about a search that never happened.
    private var isQueryTooShort: Bool {
        !AddMembersSearchViewModel.isSearchable(searchText)
    }

    private var isPhoneQueryTooShort: Bool {
        AddMembersSearchViewModel.isNumericQuery(searchText)
            && AddMembersSearchViewModel.digitCount(searchText)
                < AddMembersSearchViewModel.minimumPhoneDigits
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        searchField

                        Text("subtitle_find_people_action".localized)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        results
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("find_people_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
            .onAppear {
                // Assigning the field is enough: `onChange` below runs the search,
                // so seeding it here too would fire two requests for one query.
                guard searchText.isEmpty, !initialQuery.isEmpty else { return }
                searchText = initialQuery
            }
            .onChange(of: searchText) { newValue in
                let clamped = AddMembersSearchViewModel.clampedQuery(newValue)
                if clamped != newValue {
                    searchText = clamped
                    return
                }
                searchViewModel.search(clamped)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            TextField(
                "",
                text: $searchText,
                prompt: Text("placeholder_search_people".localized)
                    .foregroundColor(palette.textSecondary)
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.primary)
            .submitLabel(.search)
            .autocorrectionDisabled()
            // A search box narrows a directory; it must never mutate the query
            // with autocapitalization the way a name field would.
            .textInputAutocapitalization(.never)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                        .appMinimumHitTarget(44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("accessibility_clear_search".localized)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    @ViewBuilder
    private var results: some View {
        if isQueryTooShort {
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
            // A failed /users request must never read as "there is nobody by that
            // name"; recovery is offered in place.
            AppErrorBanner(
                message: loadError,
                onRetry: { searchViewModel.retry() },
                serverError: searchViewModel.errorPayload
            )
        } else if searchViewModel.users.isEmpty {
            AppEmptyState(
                systemImage: "person.2.slash",
                title: "label_no_users_found".localized,
                // The server's own two rules — name matched by prefix, phone
                // matched in full — are the difference between a real miss and a
                // query that could never have matched.
                subtitle: "subtitle_search_directory_hint".localized
            )
            .chatCardStyle(cornerRadius: AppRadius.small)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(searchViewModel.users.enumerated()), id: \.element.id) { index, user in
                    row(for: user)

                    if let pairErrorMessage, pairErrorUserId == user.id {
                        Text(pairErrorMessage)
                            .font(.footnote)
                            .foregroundStyle(AppColors.error)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, AppSpacing.medium)
                            .padding(.bottom, AppSpacing.small)
                    }

                    if index < searchViewModel.users.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                        )
                    }
                }
            }
            .chatCardStyle(cornerRadius: AppRadius.small)
        }
    }

    private func row(for user: User) -> some View {
        // The live /users search matches `display_name`, so the row prints it:
        // matching on the chosen name and rendering the MyID legal name makes the
        // result look like a stranger the searcher never typed.
        let displayName = user.resolvedDisplayName.isEmpty
            ? "user_default_name".localized
            : user.resolvedDisplayName
        let isOpening = openingUserId == user.id

        return Button {
            openPairChat(with: user)
        } label: {
            HStack(spacing: AppSpacing.medium) {
                AppAvatar(name: displayName, size: AppIconSize.medium)

                VStack(alignment: .leading, spacing: 3) {
                    Text(displayName)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(user.phone ?? "label_no_phone".localized)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
                .layoutPriority(1)

                Spacer(minLength: 8)

                if isOpening {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .accessibilityElement(children: .combine)
    }

    private func openPairChat(with user: User) {
        // The same gate every other money entry point applies, so a new route into
        // a money chat cannot become a way around it.
        appState.performAfterIdentityVerification {
            Task {
                openingUserId = user.id
                pairErrorMessage = nil
                pairErrorUserId = nil
                let pair = await pairsViewModel.createPair(with: user.id)
                openingUserId = nil

                guard let pair else {
                    AppHaptics.error()
                    pairErrorMessage = pairsViewModel.errorMessage.flatMap { $0.isEmpty ? nil : $0 }
                        ?? ErrorMessageResolver.fallbackMessage
                    pairErrorUserId = user.id
                    return
                }

                AppHaptics.success()
                dismiss()
                onOpenPair(pair.id)
            }
        }
    }
}
