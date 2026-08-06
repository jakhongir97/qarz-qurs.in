import SwiftUI

struct CreateGroupView: View {
    @ObservedObject var viewModel: GroupsViewModel
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var title = ""
    @State private var description = ""
    @State private var showDiscardDialog = false
    /// Set once the group exists on the server, so creation continues straight
    /// into picking members instead of dropping the user back on the list.
    @State private var createdGroupId: Int?
    @State private var showAddMembers = false
    /// Bound, not just listed: without a `selection:` binding the sheet opens at the
    /// first detent and only the user's drag can promote it, which left the pushed
    /// member picker (search field + keyboard + pinned CTA) with room for about one
    /// result row.
    @State private var detent: PresentationDetent = .medium
    /// Debug-catalog fixtures seed a failure into the shared view model on
    /// purpose; only production entries clear it on appear.
    private let isDebugSeeded: Bool
    @FocusState private var focusedField: Field?

    struct DebugSeed {
        let title: String
        let description: String
        let showDiscardDialog: Bool

        init(
            title: String = "",
            description: String = "",
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.description = description
            self.showDiscardDialog = showDiscardDialog
        }
    }

    private enum Field {
        case title
        case description
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// Both fields are screened server-side — `CreateGroupRequest.php:19-21`
    /// says so in as many words ("Both fields are read by every other member, so
    /// both are screened") — and the refusal arrives as
    /// `errors.title[0]` / `errors.description[0]`, never as a top-level code.
    private func contentNotice(for text: String, field: String) -> ComposerContentNotice? {
        ComposerContentCheck.notice(
            for: text,
            field: field,
            refusedFields: viewModel.objectionableFields
        )
    }

    private func clearContentRefusals() {
        guard !viewModel.objectionableFields.isEmpty else { return }
        viewModel.objectionableFields = []
    }

    private var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasUnsavedChanges: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init(
        viewModel: GroupsViewModel,
        autoFocusTitleField: Bool = false,
        debugSeed: DebugSeed? = nil
    ) {
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.autoFocusTitleField = autoFocusTitleField
        self.isDebugSeeded = debugSeed != nil
        if let debugSeed {
            _title = State(initialValue: debugSeed.title)
            _description = State(initialValue: debugSeed.description)
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(spacing: AppSpacing.xxLarge) {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        // Truncating at the backend's own ceiling keeps the rule
                        // where the person can feel it: typing simply stops, rather
                        // than a submitted form bouncing back with an unreadable
                        // 422. Paste is covered too, since it comes through the
                        // clamped binding like every keystroke does.
                        formField(
                            title: "label_group_name".localized,
                            text: $title,
                            placeholder: "placeholder_group_name_hint".localized,
                            axis: .horizontal,
                            // A group name is `max:120`, not the 255 every other
                            // title in the app gets (`CreateGroupRequest.php:20`).
                            characterLimit: CreateDebtFieldLimits.groupTitle,
                            contentNotice: contentNotice(
                                for: title,
                                field: ComposerContentCheck.Field.title
                            )
                        )
                        .focused($focusedField, equals: .title)
                        // A group name is a proper noun, not prose: autocorrect
                        // would fight names like "Fam" or "Uz Trip", but each
                        // word still wants its capital ("Trip To Bukhara").
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)
                        // Return advances to the description rather than
                        // dismissing the keyboard mid-form.
                        .submitLabel(.next)
                        .onSubmit { focusedField = .description }

                        formField(
                            title: "label_description_optional".localized,
                            text: $description,
                            placeholder: "placeholder_group_description_hint".localized,
                            axis: .vertical,
                            // `description` is `max:2000` (`CreateGroupRequest.php:21`)
                            // — the same ceiling a `note` gets, under a different
                            // wire key. It carried no clamp at all.
                            characterLimit: CreateDebtFieldLimits.groupDescription,
                            contentNotice: contentNotice(
                                for: description,
                                field: ComposerContentCheck.Field.description
                            )
                        )
                        .focused($focusedField, equals: .description)
                    }
                    .padding(AppSpacing.xLarge)
                    .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: AppSpacing.small) {
                // One error grammar app-wide: colour on the icon, the message
                // in primary ink — a red paragraph shouts and reads worse at
                // the same size. And like Create Bundle, the failure docks with
                // the button that produced it instead of floating mid-scroll
                // where a scrolled-down form hides it entirely.
                if let error = viewModel.errorMessage, !error.isEmpty {
                    AppErrorBanner(message: error)
                }

                Button {
                    Task {
                        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let created = await viewModel.createGroup(
                            title: trimmedTitle,
                            description: trimmedDescription
                        ) {
                            AppHaptics.success()
                            // Straight into the member picker: a group with only
                            // its creator in it cannot split anything, and the
                            // add-members entry is otherwise three taps away.
                            createdGroupId = created.id
                            showAddMembers = true
                        } else {
                            AppHaptics.error()
                        }
                    }
                } label: {
                    HStack(spacing: AppSpacing.small) {
                        if viewModel.isLoading {
                            // Same pending grammar as Create Bundle, the sibling
                            // form a user meets minutes later: the button keeps a
                            // label instead of collapsing to an unlabelled slab
                            // whose meaning depends on remembering what was there.
                            ProgressView()
                            Text("status_creating".localized)
                                .font(.headline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        } else {
                            Text("button_create_group".localized)
                                .font(.headline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                }
                .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                .disabled(!isFormValid || viewModel.isLoading || createdGroupId != nil)
            }
            .appScreenGutter()
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.background)
            .animation(AppMotion.quick, value: viewModel.errorMessage)
        }
        .navigationTitle("title_new_group".localized)
        .navigationBarTitleDisplayMode(.inline)
        // One exit, one behaviour: the system back button (and its swipe)
        // discarded a typed draft silently while Cancel politely asked.
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled(hasUnsavedChanges)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("cancel".localized) { handleDismiss() }
                    .foregroundStyle(.secondary)
            }
        }
        .navigationDestination(isPresented: $showAddMembers) {
            if let createdGroupId {
                // Deliberately un-gated, unlike the three entry points on the group
                // screens: `CreateGroupAction` sets `owner_id` to the caller, so the
                // person standing here IS the owner the `archive` ability
                // (AddGroupMemberController.php:25 → GroupPolicy::archive) demands.
                AddMembersView(groupId: createdGroupId) { dismiss() }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // A compact two-field form opens at medium; pushing the member picker
        // promotes the sheet to large through the binding below (see `detent`).
        // The grabber states that it is still a draggable sheet.
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onChange(of: showAddMembers) { isShowingPicker in
            // Any entry into the picker gets the whole sheet, not only the one
            // straight after a successful create.
            guard isShowingPicker else { return }
            detent = .large
        }
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A content refusal describes the exact text that was submitted; one
        // keystroke later it accuses a field the user has already corrected.
        .onChange(of: title) { _ in clearContentRefusals() }
        .onChange(of: description) { _ in clearContentRefusals() }
        .onAppear {
            // The shared GroupsViewModel also carries list-refresh failures;
            // an unrelated stale error must not sit under an untouched form.
            if !isDebugSeeded {
                viewModel.errorMessage = nil
                viewModel.objectionableFields = []
            }
        }
        // Presentation-safe autofocus: yield once so the field is in the hierarchy
        // and the sheet has settled, replacing a fixed 0.25s delay that raised the
        // keyboard a beat AFTER the sheet had finished animating — and that could
        // fire before the field existed at all on a busy launch. Same beat as the
        // other create sheets (CreateBundleView, CreatePairDebtView).
        .task {
            guard autoFocusTitleField else { return }
            await Task.yield()
            focusedField = .title
        }
    }

    private func formField(
        title: String,
        text: Binding<String>,
        placeholder: String,
        axis: Axis,
        characterLimit: Int? = nil,
        contentNotice: ComposerContentNotice? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            // Tertiary ink, clearly lighter than entered text: an empty field
            // must never read as filled while the CTA sits disabled.
            TextField(
                "",
                text: text.composerClamped(to: characterLimit),
                prompt: Text(placeholder).foregroundColor(OnboardingColors.textTertiary),
                axis: axis
            )
            .font(axis == .horizontal ? .title3.weight(.semibold) : .body.weight(.medium))
            .foregroundStyle(.primary)
            .lineLimit(axis == .vertical ? 3...5 : 1...1)
            .padding(AppSpacing.medium)
            .frame(minHeight: axis == .vertical ? 96 : 64, alignment: axis == .vertical ? .top : .center)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )

            if let counterText = ComposerTextClamp.counterText(
                for: text.wrappedValue,
                limit: characterLimit
            ) {
                Text(counterText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // A live hint on a field the user is already reading;
                    // VoiceOver gets the cap through the field's own value.
                    .accessibilityHidden(true)
            }

            if let contentNotice {
                ComposerContentNoticeLabel(notice: contentNotice)
            }
        }
    }

    private func handleDismiss() {
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }
}
