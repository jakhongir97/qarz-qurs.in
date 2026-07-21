import SwiftUI

struct CreateGroupView: View {
    @ObservedObject var viewModel: GroupsViewModel
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var title = ""
    @State private var description = ""
    @State private var showDiscardDialog = false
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
        if let debugSeed {
            _title = State(initialValue: debugSeed.title)
            _description = State(initialValue: debugSeed.description)
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: AppSpacing.xxLarge) {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        formField(
                            title: "label_group_name".localized,
                            text: $title,
                            placeholder: "placeholder_weekend_trip".localized,
                            axis: .horizontal
                        )
                        .focused($focusedField, equals: .title)

                        formField(
                            title: "label_description_optional".localized,
                            text: $description,
                            placeholder: "placeholder_shared_costs".localized,
                            axis: .vertical
                        )
                        .focused($focusedField, equals: .description)
                    }
                    .padding(AppSpacing.xLarge)
                    .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)

                    if let error = viewModel.errorMessage, !error.isEmpty {
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(AppSpacing.medium)
                            .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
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
                    let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
                    if await viewModel.createGroup(title: trimmedTitle, description: trimmedDescription) {
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(AppColors.onPrimary)
                    } else {
                        Text("button_create_group".localized)
                            .font(.headline.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                }
                .foregroundStyle(AppColors.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 56)
                .padding(.vertical, AppSpacing.xSmall)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.small)
            .disabled(!isFormValid || viewModel.isLoading)
            .opacity(isFormValid ? 1 : 0.55)
            .background(AppColors.background)
        }
        .navigationTitle("title_new_group".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("cancel".localized) { handleDismiss() }
                    .foregroundStyle(.secondary)
            }
        }
        .scrollDismissesKeyboard(.interactively)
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

    private func formField(
        title: String,
        text: Binding<String>,
        placeholder: String,
        axis: Axis
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            TextField(
                "",
                text: text,
                prompt: Text(placeholder).foregroundColor(palette.textSecondary),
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
