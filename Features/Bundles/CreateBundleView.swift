
import SwiftUI

struct CreateBundleView: View {
    private enum FocusField: Hashable {
        case title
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

    private var hasUnsavedChanges: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init(
        viewModel: BundlesViewModel,
        onCreated: ((ExpenseBundle) -> Void)? = nil,
        autoFocusTitleField: Bool = false,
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
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: AppSpacing.xxLarge) {
                        VStack(spacing: AppSpacing.large) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_title".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)
                                
                                // Placeholders sit at tertiary strength with an
                                // explicit "e.g." so a suggestive empty field can
                                // never be mistaken for a completed one.
                                TextField("", text: $title, prompt: Text("placeholder_bundle_title_hint".localized).foregroundColor(OnboardingColors.textTertiary))
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, AppSpacing.medium)
                                    .frame(minHeight: 64)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                            .stroke(palette.border, lineWidth: 0.75)
                                    )
                                    .focused($focusedField, equals: .title)
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_note_optional".localized)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)
                                
                                TextField(
                                    "",
                                    text: $note,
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
                                            .stroke(palette.border, lineWidth: 0.75)
                                    )
                            }
                        }
                        .padding(AppSpacing.xLarge)
                        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            BundleStatusBanner(message: error)
                        }
                    }
                    .padding(.horizontal, AppSpacing.large)
                    .padding(.top, AppSpacing.medium)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button {
                    Task {
                        if let createdBundle = await viewModel.createBundle(title: title, note: note) {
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
                .disabled(title.isEmpty || viewModel.isLoading)
                .padding(.horizontal, AppSpacing.large)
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
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form may only leave through Cancel, which routes into the
        // discard-changes dialog; swipe-down must not silently drop input.
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
        .onAppear {
            guard autoFocusTitleField else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                focusedField = .title
            }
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
