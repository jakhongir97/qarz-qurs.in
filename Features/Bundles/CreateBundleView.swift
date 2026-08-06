
import SwiftUI

struct CreateBundleView: View {
    private enum FocusField: Hashable {
        case title
        case note
    }

    struct DebugSeed {
        let title: String
        let note: String
        let showDiscardDialog: Bool

        init(
            title: String = "",
            note: String = "",
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.note = note
            self.showDiscardDialog = showDiscardDialog
        }
    }

    @ObservedObject var viewModel: BundlesViewModel
    var onCreated: ((ExpenseBundle) -> Void)? = nil
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var title: String = ""
    @State private var note: String = ""
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: FocusField?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasUnsavedChanges: Bool {
        !trimmedTitle.isEmpty || !trimmedNote.isEmpty
    }

    /// The active field earns a visible edge, not just a caret: on a flat
    /// gray-on-gray form the blinking cursor is the only thing that moves.
    private func fieldStroke(for field: FocusField) -> Color {
        focusedField == field ? AppColors.primary : palette.border
    }

    private func fieldStrokeWidth(for field: FocusField) -> CGFloat {
        focusedField == field ? 1.5 : AppHairline.width(for: colorScheme)
    }

    /// Both fields are read by everyone in the group, so both are screened. The
    /// label says "Description" but the wire key is `note`
    /// (`CreateExpenseBundleController.php:32`), and the server's refusal is
    /// keyed on the wire name — matching on the label would silently never fire.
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

    init(
        viewModel: BundlesViewModel,
        onCreated: ((ExpenseBundle) -> Void)? = nil,
        // Creating an obligation is the app's core repeated action; landing on
        // a keyboard-less form taxed every one of them with an extra tap.
        autoFocusTitleField: Bool = !RuntimeEnvironment.isRunningTests,
        debugSeed: DebugSeed? = nil
    ) {
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.onCreated = onCreated
        self.autoFocusTitleField = autoFocusTitleField
        if let debugSeed {
            _title = State(initialValue: debugSeed.title)
            _note = State(initialValue: debugSeed.note)
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        // A first-time creator has no model of what a bundle is;
                        // the concept has to arrive before the two fields do.
                        Text("create_bundle_explainer".localized)
                            .font(.subheadline)
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(spacing: AppSpacing.large) {
                            VStack(alignment: .leading, spacing: 8) {
                                // Same label grammar as the group form: a name
                                // and a description, never "Title" and "Note".
                                Text("label_bundle_name".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)

                                // Placeholders sit at tertiary strength with an
                                // explicit "e.g." so a suggestive empty field can
                                // never be mistaken for a completed one.
                                // `title` is `max:255`
                                // (`CreateExpenseBundleController.php:31`); the
                                // field carried no clamp of any kind, so a long
                                // name reached the server and came back as an
                                // unattributed 422 on a finished form.
                                TextField(
                                    "",
                                    text: $title.composerClamped(to: CreateDebtFieldLimits.title),
                                    prompt: Text("placeholder_bundle_title_hint".localized).foregroundColor(OnboardingColors.textTertiary)
                                )
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, AppSpacing.medium)
                                    .frame(minHeight: 64)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                            .stroke(
                                                fieldStroke(for: .title),
                                                lineWidth: fieldStrokeWidth(for: .title)
                                            )
                                    )
                                    .focused($focusedField, equals: .title)
                                    .autocorrectionDisabled()

                                if let notice = contentNotice(
                                    for: title,
                                    field: ComposerContentCheck.Field.title
                                ) {
                                    ComposerContentNoticeLabel(notice: notice)
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_description_optional".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)

                                // The wire key is `note`, `max:2000`
                                // (`CreateExpenseBundleController.php:32`) — and
                                // it is sent as `""` rather than omitted when
                                // empty, so the clamp is the only thing standing
                                // between a pasted essay and a 422.
                                TextField(
                                    "",
                                    text: $note.composerClamped(to: CreateDebtFieldLimits.note),
                                    prompt: Text("placeholder_note".localized).foregroundColor(OnboardingColors.textTertiary),
                                    axis: .vertical
                                )
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(3...5)
                                    .padding(AppSpacing.medium)
                                    .frame(minHeight: 96, alignment: .top)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                            .stroke(
                                                fieldStroke(for: .note),
                                                lineWidth: fieldStrokeWidth(for: .note)
                                            )
                                    )
                                    .focused($focusedField, equals: .note)

                                if let counterText = ComposerTextClamp.counterText(
                                    for: note,
                                    limit: CreateDebtFieldLimits.note
                                ) {
                                    Text(counterText)
                                        .font(.footnote.weight(.medium))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.textSecondary)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                        .accessibilityHidden(true)
                                }

                                if let notice = contentNotice(
                                    for: note,
                                    field: ComposerContentCheck.Field.note
                                ) {
                                    ComposerContentNoticeLabel(notice: notice)
                                }
                            }
                        }
                        .padding(AppSpacing.xLarge)
                        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
                        .animation(AppMotion.quick, value: focusedField)
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: AppSpacing.small) {
                    // The failure docks with the button that produced it rather
                    // than floating in the empty middle of the form.
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        AppErrorBanner(message: error)
                    }

                    Button {
                        Task {
                            if let createdBundle = await viewModel.createBundle(
                                title: trimmedTitle,
                                note: trimmedNote
                            ) {
                                onCreated?(createdBundle)
                                dismiss()
                            }
                        }
                    } label: {
                        HStack(spacing: AppSpacing.small) {
                            if viewModel.isLoading {
                                ProgressView()
                                Text("status_creating".localized)
                                    .font(.headline.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            } else {
                                Text("create_bundle".localized)
                                    .font(.headline.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                    // A single space is not a name: gate and submit on the
                    // trimmed value so a blank-titled bundle cannot be created.
                    .disabled(trimmedTitle.isEmpty || viewModel.isLoading)
                }
                .appScreenGutter()
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
            }
            .navigationTitle("title_new_bundle".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        // Form-heavy create sheet: large detent plus the grabber the dark-mode
        // sheet edge cannot draw on its own.
        .appSheetChrome(detents: [.large])
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form may only leave through Cancel, which routes into the
        // discard-changes dialog; swipe-down must not silently drop input.
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
        // A content refusal describes the exact text that was submitted; one
        // keystroke later it accuses a field the user has already corrected.
        .onChange(of: title) { _ in clearContentRefusals() }
        .onChange(of: note) { _ in clearContentRefusals() }
        // Presentation-safe autofocus: yield once so the field is in the
        // hierarchy and the sheet has settled, replacing a fragile asyncAfter
        // delay (matches the shared .autoFocus beat used by the other create sheets).
        .task {
            guard autoFocusTitleField else { return }
            await Task.yield()
            focusedField = .title
        }
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }
}
