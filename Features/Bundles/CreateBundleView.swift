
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
                
                ScrollView {
                    VStack(spacing: 32) {
                        // Header Icon
                        ZStack {
                            Image(systemName: "square.stack.3d.up.fill")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .frame(width: 80, height: 80)
                        .chatCardStyle(cornerRadius: 24)
                        .padding(.top, 40)
                        
                        VStack(spacing: 8) {
                            Text("create_bundle".localized)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)
                            
                            Text("create_bundle_subtitle".localized)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        
                        // Form Inputs
                        VStack(spacing: 20) {
                            // Title Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_title".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                
                                TextField("", text: $title, prompt: Text("placeholder_bundle_title".localized).foregroundColor(palette.textSecondary))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(18)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(palette.border, lineWidth: 1)
                                    )
                                    .focused($focusedField, equals: .title)
                            }
                            
                            // Note Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_note_optional".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                
                                TextField("", text: $note, prompt: Text("placeholder_note".localized).foregroundColor(palette.textSecondary))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(18)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(palette.border, lineWidth: 1)
                                    )
                            }
                        }
                        .padding(18)
                        .chatCardStyle(cornerRadius: 22)
                        .padding(.horizontal, 24)

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(AppColors.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .chatCardStyle(cornerRadius: 16)
                                .padding(.horizontal, 24)
                        }
                        
                        // Create Button
                        Button {
                            Task {
                                if let createdBundle = await viewModel.createBundle(title: title, note: note) {
                                    onCreated?(createdBundle)
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isLoading {
                                    ProgressView()
                                        .tint(AppColors.background)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20, weight: .bold))
                                    
                                    Text("create_bundle".localized)
                                        .font(.system(size: 17, weight: .bold))
                                }
                            }
                            .foregroundStyle(AppColors.background)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(AppColors.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .opacity(title.isEmpty ? 0.5 : 1.0)
                        }
                        .disabled(title.isEmpty || viewModel.isLoading)
                        .padding(.horizontal, 24)
                        
                        Spacer()
                    }
                }
            }
            .navigationTitle("title_new_bundle".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .keyboardToolbar()
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        .onAppear {
            guard autoFocusTitleField else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                focusedField = .title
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
