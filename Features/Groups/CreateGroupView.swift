
import SwiftUI

struct CreateGroupView: View {
    @ObservedObject var viewModel: GroupsViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var title: String = ""
    @State private var description: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Group Info")) {
                    TextField("Group Name", text: $title)
                        .foregroundColor(AppColors.textPrimary)
                    
                    TextField("Description (Optional)", text: $description)
                        .foregroundColor(AppColors.textPrimary)
                }
                
                Section {
                    Button(action: {
                        Task {
                            if await viewModel.createGroup(title: title, description: description) {
                                dismiss()
                            }
                        }
                    }) {
                        if viewModel.isLoading {
                            ProgressView()
                        } else {
                            Text("Create Group")
                                .bold()
                        }
                    }
                    .disabled(title.isEmpty || viewModel.isLoading)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColors.textPrimary)
                    .foregroundColor(AppColors.background)
                }
            }
            .navigationTitle("New Group")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .keyboardToolbar()
            .dismissKeyboardOnTap()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.error)
                }
            }
        }
    }
}
