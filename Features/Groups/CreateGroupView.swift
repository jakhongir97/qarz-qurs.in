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
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(palette.surfaceAlt)
                                .frame(width: 68, height: 68)
                                .overlay(
                                    Circle()
                                        .stroke(palette.border, lineWidth: 1)
                                )
                            Image(systemName: "person.3.fill")
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.primary)
                        }

                        Text("title_create_group_chat".localized)
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(.primary)

                        Text("subtitle_create_group".localized)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .chatCardStyle(cornerRadius: 22)

                    VStack(alignment: .leading, spacing: 14) {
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
                    .padding(16)
                    .chatCardStyle(cornerRadius: 22)

                    if let error = viewModel.errorMessage, !error.isEmpty {
                        Text(error)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppColors.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .chatCardStyle(cornerRadius: 16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 120)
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
                            .tint(AppColors.background)
                    } else {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 15, weight: .bold))
                        Text("button_create_group".localized)
                            .font(.system(size: 16, weight: .bold))
                    }
                }
                .foregroundStyle(AppColors.background)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    LinearGradient(
                        colors: [AppColors.primary, AppColors.primary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .disabled(!isFormValid || viewModel.isLoading)
            .opacity(isFormValid ? 1 : 0.55)
            .background(.clear)
        }
        .navigationTitle("title_new_group".localized)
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
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textSecondary)

            TextField(
                "",
                text: text,
                prompt: Text(placeholder).foregroundColor(palette.textSecondary),
                axis: axis
            )
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(.primary)
            .lineLimit(axis == .vertical ? 3...5 : 1...1)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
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
