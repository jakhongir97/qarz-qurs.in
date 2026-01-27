
import SwiftUI

struct CreateBundleView: View {
    @ObservedObject var viewModel: BundlesViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var title: String = ""
    @State private var note: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Bundle Detail")) {
                    TextField("Title (e.g. Ski Trip)", text: $title)
                    TextField("Note", text: $note)
                }
                
                Section {
                    Button(action: {
                        Task {
                            if await viewModel.createBundle(title: title, note: note) {
                                dismiss()
                            }
                        }
                    }) {
                        if viewModel.isLoading {
                            ProgressView()
                        } else {
                            Text("Create Bundle")
                                .bold()
                        }
                    }
                    .disabled(title.isEmpty || viewModel.isLoading)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColors.primary)
                    .foregroundColor(AppColors.background)
                }
            }
            .navigationTitle("New Bundle")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .keyboardToolbar()
            .dismissKeyboardOnTap()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}
