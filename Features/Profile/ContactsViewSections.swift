import SwiftUI
import UIKit

struct ContactsSyncReminderSection: View {
    let onSync: () -> Void
    let onSnooze: () -> Void
    /// The same guard the Friends card's Sync row carries. Without it this CTA
    /// stayed live during the initial fetch, where `syncDeviceContacts()` bails
    /// before the request and the tap does nothing at all.
    var isSyncDisabled = false

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("find_friends_message".localized)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                // The app's one CTA anatomy — 56pt tall, AppRadius.medium — in
                // place of the 40pt/10pt pair this card had invented for
                // itself. Stacked rather than side by side because
                // "Синхронизировать контакты" and "Hozircha oʻtkazib yuborish"
                // cannot share a row at .headline without shredding.
                VStack(spacing: AppSpacing.small) {
                    Button(action: onSync) {
                        Text("button_sync_contacts".localized)
                            .font(.headline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.appPrimary())
                    .disabled(isSyncDisabled)

                    Button(action: onSnooze) {
                        Text("skip_for_now".localized)
                            .font(.headline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(ContactsSecondaryButtonStyle())
                }
            }
            .padding(.vertical, AppSpacing.xSmall)
        } header: {
            AppSectionHeader(title: "sync_contacts".localized, style: .eyebrow)
        }
        .textCase(nil)
    }
}

/// The quiet half of a CTA pair. It borrows `AppPrimaryButtonStyle`'s geometry
/// — 56pt tall, `AppRadius.medium` continuous, the one press response — so a
/// secondary action reads as the same family of control instead of a shorter
/// capsule with its own corner radius.
private struct ContactsSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
        let foreground = isEnabled ? AppColors.textPrimary : AppColors.textSecondary

        return configuration.label
            .foregroundStyle(foreground)
            .tint(foreground)
            .padding(.horizontal, AppSpacing.medium)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(
                isEnabled ? AppColors.surfaceHighlight : AppColors.tertiaryBackground,
                in: shape
            )
            .overlay(
                shape.stroke(AppColors.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            .contentShape(shape)
            .appPressFeedback(isPressed: configuration.isPressed, reduceMotion: reduceMotion)
    }
}

struct ContactsFriendsSection: View {
    let contacts: [Contact]
    let isLoadingContacts: Bool
    /// A device sync is user-initiated and owns the Sync row's spinner; the
    /// initial fetch spins in the inline loading row instead.
    let isSyncing: Bool
    /// Only the tapped row may spin. A global flag turned every visible row
    /// into a progress indicator for a single action.
    let creatingPairContactId: Int?
    let onSync: () -> Void
    let onSelectContact: (Contact) -> Void
    var loadError: String? = nil
    var onRetry: () -> Void = {}
    var showsOpenSettings = false
    var onOpenSettings: () -> Void = {}
    /// An action failure belongs under the row that caused it, not in a
    /// page-level banner two sections below the card.
    var actionError: String? = nil
    var actionErrorContactId: Int? = nil
    var onInvite: () -> Void = {}
    /// A live filter over name/phone driven by the screen's search field. Empty
    /// means "show everything"; the empty-state decision still keys off the full
    /// `contacts` list so a no-match search never claims "you have no contacts".
    var searchText: String = ""

    private var filteredContacts: [Contact] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return contacts }
        return contacts.filter { contact in
            let name = ContactPresentation(contact: contact).displayName.lowercased()
            return name.contains(query)
                || contact.formattedPhone?.lowercased().contains(query) == true
                || contact.phone?.lowercased().contains(query) == true
        }
    }

    var body: some View {
        Section {
            Button(action: onSync) {
                HStack(spacing: 10) {
                    // The leading glyph itself spins while a sync is in flight
                    // (iOS 17+) — an on-brand cue that matches its circular-
                    // arrows semantics — so the trailing chevron can stay
                    // mounted as a stable affordance.
                    ContactsSettingsIcon(
                        icon: "arrow.triangle.2.circlepath",
                        color: AppColors.primary,
                        isSpinning: isSyncing
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text("button_sync_contacts".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("contacts_sync_desc".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // The resting state has to advertise the action: the
                    // sibling Invites rows carry this same chevron, so without
                    // it this row reads as static description.
                    if isSyncing {
                        ProgressView()
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .disabled(isLoadingContacts)

            if isLoadingContacts && !isSyncing && contacts.isEmpty {
                ContactsLoadingRow(title: "loading_contacts".localized)
            } else if let loadError, !loadError.isEmpty {
                // A load failure must replace the neutral empty state — never
                // tell the user "you have no contacts" when the truth is
                // "loading failed". Contacts that did load stay visible below.
                ContactsLoadErrorRow(
                    message: loadError,
                    showsOpenSettings: showsOpenSettings,
                    onRetry: onRetry,
                    onOpenSettings: onOpenSettings
                )

                contactRows
            } else if !contacts.isEmpty && filteredContacts.isEmpty {
                // A search that matches nobody is not "you have no contacts", and
                // it is not a broken card either. It sits after the load-error
                // branch on purpose: a real failure must never be replaced by
                // "No matches". No invite action hangs off it — the invite loop
                // is a dead end server-side, so pointing a frustrated searcher at
                // it would only manufacture a second one.
                AppEmptyState(
                    systemImage: "magnifyingglass",
                    title: "balance_no_results_title".localized,
                    subtitle: "subtitle_try_search".localized
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            } else if contacts.isEmpty {
                // Centred on its own glyph so the block stops fighting the
                // sync row's text column, and carrying the one action that
                // resolves it.
                AppEmptyState(
                    systemImage: "person.2",
                    title: "no_contacts_title".localized,
                    subtitle: "no_contacts_desc".localized,
                    actionTitle: "action_invite_friend".localized,
                    action: onInvite
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            } else {
                contactRows
            }

            // A failure that names no row still stays inside the card whose
            // action produced it.
            if let actionError, !actionError.isEmpty, actionErrorContactId == nil {
                AppErrorBanner(message: actionError)
                    .padding(.vertical, 4)
            }
        } header: {
            AppSectionHeader(
                title: "section_friends".localized,
                // The badge counts the rows the card is actually showing. Counting
                // the unfiltered roster is how "Friends 12" came to sit above a
                // card with nothing in it during a no-match search.
                count: filteredContacts.isEmpty ? nil : filteredContacts.count,
                style: .eyebrow
            )
        }
        .textCase(nil)
    }

    @ViewBuilder
    private var contactRows: some View {
        ForEach(filteredContacts) { contact in
            Button {
                onSelectContact(contact)
            } label: {
                ContactSettingsRow(
                    contact: contact,
                    isLoading: creatingPairContactId == contact.id
                )
            }
            .disabled(creatingPairContactId != nil || !contact.isVerified)
            // The row is the single target and the bubble is decoration, so the
            // whole row announces one destination instead of two.
            .accessibilityElement(children: .combine)
            .accessibilityHint(
                contact.isVerified
                    ? "chat_open_hint".localized
                    : "contact_identity_unverified_hint".localized
            )
            // A financial contact list is exactly where a copy-number courtesy is
            // expected, so long-press keeps it. The invite that used to sit here —
            // and in a trailing swipe — is gone: everyone in this list is already a
            // registered Qarz-Qurs user, which is the one invite the server always
            // refuses (409 contact.user_already_registered), and the row-scoped
            // gesture promised to invite *that* person while opening an empty form.
            // The two honest entry points are the empty state and the Invites
            // section.
            .contextMenu {
                // Nothing to copy for a contact with no readable number, and
                // assigning nil would silently wipe whatever the person already
                // had on the clipboard.
                if let formattedPhone = contact.formattedPhone {
                    Button {
                        UIPasteboard.general.string = formattedPhone
                        AppHaptics.selection()
                    } label: {
                        Label("label_phone_number".localized, systemImage: "doc.on.doc")
                    }
                }
            }

            if let actionError, !actionError.isEmpty, actionErrorContactId == contact.id {
                AppErrorBanner(message: actionError)
                    .padding(.vertical, 4)
            }
        }
    }
}

/// The one labeled loading row — the same shape Activity, Home and Chats use
/// (`AppSpacing.small` gutter, `.subheadline` secondary copy, one combined
/// VoiceOver stop). This screen used to render its wait at `.body` with a
/// literal 10pt gutter and two separate accessibility elements, so an identical
/// pause looked and sounded like a different state here.
struct ContactsLoadingRow: View {
    let title: String

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            ProgressView()
                .tint(.primary)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // One spoken sentence: "Loading contacts", not a spinner and a label
        // as two separate stops.
        .accessibilityElement(children: .combine)
    }
}

struct ContactsLoadErrorRow: View {
    let message: String
    let showsOpenSettings: Bool
    let onRetry: () -> Void
    let onOpenSettings: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        // One error grammar app-wide: message plus an in-place Retry. Only the
        // permissions case adds a second escape hatch beneath it.
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AppErrorBanner(message: message, onRetry: onRetry)

            if showsOpenSettings {
                Button {
                    onOpenSettings()
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    Text("action_open_settings".localized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ContactsInvitesSection: View {
    let onInvite: () -> Void
    let onAcceptInvite: () -> Void
    /// Directory search. It leads the section because it is the only row here that
    /// actually reaches somebody: the invite loop mints a link that resolves to
    /// nothing, and the codes it hands out redeem nothing (see the footer).
    var onFindPeople: (() -> Void)? = nil

    var body: some View {
        Section {
            if let onFindPeople {
                Button(action: onFindPeople) {
                    HStack(spacing: 10) {
                        ContactsSettingsIcon(icon: "magnifyingglass", color: AppColors.primary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("action_find_people".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text("subtitle_find_people".localized)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Button(action: onInvite) {
                HStack(spacing: 10) {
                    ContactsSettingsIcon(icon: "person.badge.plus", color: AppColors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("action_invite_friend".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        // Not `subtitle_invite_friend` ("Send an install
                        // invitation by phone number"): the app sends nothing.
                        // The sheet's button says "Prepare Invitation" and the
                        // result is an install message the user shares themselves
                        // through a messenger of their choosing — the row is the
                        // only place that still promised a send.
                        Text("subtitle_invite_friend_prepare".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }

            Button(action: onAcceptInvite) {
                HStack(spacing: 10) {
                    ContactsSettingsIcon(icon: "link.badge.plus", color: AppColors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("action_accept_token".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("subtitle_accept_token".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        } header: {
            AppSectionHeader(title: "section_invites".localized, style: .eyebrow)
        } footer: {
            // The dead end belongs here, before the code is typed. The app used
            // to admit that invite codes redeem nothing only AFTER the user had
            // entered one, while still selling the sending half as a working
            // feature two rows above.
            Text("invite_link_not_redeemable_yet".localized)
        }
        .textCase(nil)
    }
}

struct ContactsStatusSection: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        Section {
            ContactsStatusRow(icon: icon, text: text, tint: tint)
        }
    }
}

struct InviteContactSheetView: View {
    @Binding var invitePhone: String
    /// Present once `POST /contacts/invite` answered 200 — and used ONLY as that
    /// flag. The URL it carries resolves to nothing: `InviteContactAction`
    /// generates `Str::random(32)`, returns the URL and throws the token away,
    /// no `contact_invites` table exists, and the accept endpoint links nobody
    /// (which this app already admits on the receiving side). Handing that URL to
    /// a friend spends the user's social capital on a dead link, so the sheet
    /// shares an install message instead of the address.
    let inviteLink: String?
    /// The inviter's own number, because the phone-number match performed by a
    /// device-contacts sync — not the link — is what actually puts two people in
    /// each other's Friends list.
    var inviterPhone: String? = nil
    var errorMessage: String? = nil
    /// Offered only when the refusal was 409 `contact.user_already_registered` —
    /// i.e. the person IS on Qarz-Qurs. The message tells the user to add them
    /// from their contacts, which is impossible for a number they never saved;
    /// this is the action that actually reaches them.
    var onFindThisPerson: (() -> Void)? = nil
    var isSubmitting: Bool = false
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isPhoneFocused: Bool

    /// Entry is grouped as it is typed (90 123 45 67) so the number the user is
    /// checking digit by digit matches the contact rows behind the sheet; the
    /// wire format is normalized at submit.
    private var groupedPhone: Binding<String> {
        Binding(
            get: { Self.localPhoneText(invitePhone) },
            set: { invitePhone = Self.localPhoneText($0) }
        )
    }

    /// The +998 block is fixed chrome, so the field itself only ever holds the
    /// nine local digits: pasting "+998 90 123 45 67" or "00998…" sheds the
    /// country code instead of producing a doubled prefix.
    private static func localPhoneText(_ rawInput: String) -> String {
        var digits = ""
        for scalar in rawInput.unicodeScalars where (48...57).contains(scalar.value) {
            digits.append(Character(String(scalar)))
        }

        if digits.hasPrefix("00998") {
            digits = String(digits.dropFirst(5))
        } else if digits.hasPrefix("998"), digits.count > 9 {
            digits = String(digits.dropFirst(3))
        } else if digits.hasPrefix("0"), digits.count > 9 {
            digits = String(digits.dropFirst())
        }

        return ContactPhoneNormalization.formattedWhileTyping(String(digits.prefix(9)))
    }

    /// The CTA answers the same rule the sync payload does, so an incomplete
    /// number is refused by the disabled button rather than by a generic
    /// "invite failed" from the server.
    private var isPhoneComplete: Bool {
        ContactPhoneNormalization.normalize(invitePhone) != nil
    }

    /// What the user actually sends: how to join, plus the number to sync
    /// against. A number the app cannot normalize is left out entirely rather
    /// than pasted half-formed into a message going to someone else.
    private var shareMessage: String {
        guard let inviterPhone, ContactPhoneNormalization.normalize(inviterPhone) != nil else {
            return "invite_share_message_no_phone".localized
        }
        return String(
            format: "invite_share_message".localized,
            ContactPhoneNormalization.formattedForDisplay(inviterPhone)
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // The same fixed region block sign-in uses: a labelled
                    // column with no chevron, because there is no country
                    // picker behind it — only Uzbek numbers can be invited.
                    HStack(alignment: .center, spacing: AppSpacing.small) {
                        Text(verbatim: "+998")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(AppColors.textSecondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .accessibilityHidden(true)

                        TextField("placeholder_phone_local".localized, text: groupedPhone)
                            // The +998 prefix is fixed chrome and only digits are
                            // ever valid, so a number pad (matching sign-in) drops
                            // the phone-pad telephony symbols as noise.
                            .keyboardType(.numberPad)
                            .textContentType(.telephoneNumber)
                            .monospacedDigit()
                            .focused($isPhoneFocused)
                            .frame(minHeight: 44)
                            .accessibilityLabel("label_phone_number".localized)
                    }
                } header: {
                    AppSectionHeader(title: "label_phone_number".localized, style: .eyebrow)
                } footer: {
                    // Saying how many digits are expected is cheaper than
                    // letting the server answer it with a generic failure.
                    Text("invite_phone_footer".localized)
                }
                .textCase(nil)

                // Failures must surface inside the sheet; the list behind it
                // is invisible while this is presented.
                if let errorMessage, !errorMessage.isEmpty {
                    Section {
                        AppErrorBanner(message: errorMessage)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)

                        // "…already has an account. Add them from your contacts"
                        // is an instruction the app itself made impossible for a
                        // number that was never saved to the phonebook. Directory
                        // search is the route that actually exists.
                        if let onFindThisPerson {
                            Button(action: onFindThisPerson) {
                                Label(
                                    "action_find_this_person".localized,
                                    systemImage: "magnifyingglass"
                                )
                            }
                        }
                    }
                }

                // The URL itself is deliberately never shown or shared — see
                // `inviteLink` above. Its presence only means the invite call
                // succeeded, i.e. the number is not registered yet, which is
                // exactly the person an install invitation is for.
                if inviteLink != nil {
                    Section {
                        ShareLink(item: shareMessage) {
                            Label("button_share_link".localized, systemImage: "square.and.arrow.up")
                        }
                    } header: {
                        AppSectionHeader(title: "section_invite_link".localized, style: .eyebrow)
                    } footer: {
                        Text("invite_link_not_redeemable_yet".localized)
                    }
                    .textCase(nil)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_invite_friend".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // One dominant surface per sheet: the confirming action is the
                // inverse pill pinned below; Close stays a quiet text button.
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                        .tint(AppColors.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                SheetPrimaryActionButton(
                    title: "button_get_link".localized,
                    isSubmitting: isSubmitting,
                    isDisabled: !isPhoneComplete,
                    action: { Task { await onSubmit() } }
                )
            }
            // A phone pad has no return key, so Done is the only affordance
            // that reliably puts the keyboard away here.
            .keyboardToolbar()
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isPhoneFocused = true
                }
            }
        }
    }
}

struct AcceptInviteSheetView: View {
    @Binding var inviteToken: String
    let isSubmitting: Bool
    var errorMessage: String? = nil
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isTokenFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("placeholder_token".localized, text: $inviteToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTokenFocused)
                        // Return accepts a non-empty token, matching the pinned
                        // Accept button below.
                        .submitLabel(.go)
                        .onSubmit {
                            guard !inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                            Task { await onSubmit() }
                        }
                } header: {
                    AppSectionHeader(title: "section_invite_token".localized, style: .eyebrow)
                }
                .textCase(nil)

                if let errorMessage, !errorMessage.isEmpty {
                    Section {
                        AppErrorBanner(message: errorMessage)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_accept_invite".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // One dominant surface per sheet: the confirming action is the
                // inverse pill pinned below; Close stays a quiet text button.
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                        .tint(AppColors.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                SheetPrimaryActionButton(
                    title: "button_accept".localized,
                    isSubmitting: isSubmitting,
                    isDisabled: inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    action: { Task { await onSubmit() } }
                )
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isTokenFocused = true
                }
            }
        }
    }
}

/// The single hero surface of a sheet: an inverse near-black pill (white in
/// dark mode) pinned above the keyboard/home indicator, with a spinner while
/// the action is in flight.
struct SheetPrimaryActionButton: View {
    let title: String
    let isSubmitting: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isSubmitting {
                    ProgressView()
                        .tint(AppColors.onPrimary)
                } else {
                    Text(title)
                        .font(.headline)
                }
            }
        }
        // Same fix as the legal gate in QarzQursApp: `.borderedProminent` has no
        // disabled treatment of its own, so while the sheet's field was still
        // empty it swapped in the system grey fill and the forced onPrimary ink
        // stayed on top — a near-invisible label. `.appPrimary` owns both inks
        // and the geometry; `isLoading` keeps the active fill during the
        // in-flight moment, when the button is disabled but not dead.
        .buttonStyle(.appPrimary(isLoading: isSubmitting))
        .disabled(isDisabled || isSubmitting)
        .accessibilityLabel(title)
        .padding(AppSpacing.large)
        // The app's pinned-bar dress, the same one the pay flow, the auth flow,
        // Create Group and Add Members wear: the warm opaque page fill with a
        // hairline rule across the top. `.bar` is a cool system material, so the
        // two invite sheets were the only modals in the app whose bottom chrome
        // read grey against a 0xF1F0ED page and had no boundary at all under the
        // scrolling form.
        .background(
            AppColors.background
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(AppColors.border.opacity(0.9))
                        .frame(height: 1)
                }
                // Extend the opaque fill through the home-indicator strip so the
                // form behind the pinned bar can't peek out beneath it.
                .ignoresSafeArea(.container, edges: .bottom)
        )
    }
}

struct ContactsStatusRow: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)

            // Colour stays on the glyph; the sentence itself reads in primary
            // ink, like every other banner in the app.
            Text(text)
                .font(.footnote)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }
}

struct ContactSettingsRow: View {
    let contact: Contact
    let isLoading: Bool

    var body: some View {
        let presentation = ContactPresentation(contact: contact)

        HStack(spacing: 10) {
            AppAvatar(name: presentation.displayName, size: AppIconSize.small)

            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.displayName)
                    .font(.body)
                    .foregroundStyle(.primary)
                    // A long localized name (uz/ru run much longer) must truncate
                    // cleanly rather than wrap into a vertical character-stack when
                    // squeezed on a narrow phone against the trailing chat glyph.
                    .lineLimit(1)
                    .truncationMode(.tail)

                if let formattedPhone = contact.formattedPhone {
                    Text(formattedPhone)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if !contact.isVerified {
                    Text("contact_identity_unverified".localized)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppColors.warning)
                        .lineLimit(1)
                        .padding(.horizontal, AppSpacing.small)
                        .padding(.vertical, 2)
                        .background(AppColors.warning.opacity(0.12), in: Capsule())
                }
            }
            // The name/phone column keeps its width so the fixed trailing glyph
            // never crushes it to a single character wide.
            .layoutPriority(1)

            Spacer()

            if isLoading {
                ProgressView()
            } else if !contact.isVerified {
                Image(systemName: "person.crop.circle.badge.exclamationmark")
                    .font(.body)
                    .foregroundStyle(AppColors.warning)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .accessibilityHidden(true)
            } else {
                // One chat symbol app-wide: the same bubble pair the Chats tab
                // and the money-conversation composer are branded with. The row
                // itself is the only tap target, so the glyph is decorative and
                // occupies a full comfort-size slot instead of reading as a
                // second, undersized button with its own scope.
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.body)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .accessibilityHidden(true)
            }
        }
    }
}

struct ContactsSettingsIcon: View {
    let icon: String
    let color: Color
    /// Drives an on-brand rotation on the sync glyph while a sync is in flight
    /// (iOS 17+); resting rows leave it false.
    var isSpinning: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The squircle ratio is scaled to this 28pt tile (~0.36) so it matches
        // the icon-tile family instead of a lone literal 6pt corner.
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(color)
            .frame(width: 28, height: 28)
            .overlay {
                Image(systemName: icon)
                    .font(.footnote.weight(.semibold))
                    // person.badge.plus / link.badge.plus are compound badge
                    // glyphs; hierarchical rendering tiers the badge instead of
                    // stamping it flat.
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppColors.onPrimary)
                    // A sync can run for seconds; a looping glyph is precisely the
                    // kind of continuous motion Reduce Motion asks us to stop.
                    .contactsSyncSpin(isSpinning && !reduceMotion)
            }
    }
}

private extension View {
    /// A lightweight, on-brand motion cue for the sync glyph that matches the
    /// arrow.triangle.2.circlepath semantics; it stops in place on completion.
    /// `.rotate` is iOS 18+, so iOS 17 falls back to an iterative variable-color
    /// pass and iOS 16 leaves the glyph static.
    /// `isActive` must already account for Reduce Motion: this is a *repeating*
    /// animation that runs for the whole sync, which is exactly what that setting
    /// exists to stop, so the caller passes `false` when it is on.
    @ViewBuilder
    func contactsSyncSpin(_ isActive: Bool) -> some View {
        if #available(iOS 18, *) {
            self.symbolEffect(.rotate, options: .repeating, isActive: isActive)
        } else if #available(iOS 17, *) {
            self.symbolEffect(.variableColor.iterative, isActive: isActive)
        } else {
            self
        }
    }
}
