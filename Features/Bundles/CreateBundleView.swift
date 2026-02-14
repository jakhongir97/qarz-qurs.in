
import SwiftUI

struct CreateBundleView: View {
    @ObservedObject var viewModel: BundlesViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var title: String = ""
    @State private var note: String = ""
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 32) {
                        // Header Icon
                        HStack(spacing: 12) {
                            Image(systemName: "square.stack.3d.up.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(Color(hex: "F59E0B"))
                            
                            VStack(alignment: .leading) {
                                Text("create_bundle".localized)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.primary)
                                
                                Text("create_bundle_subtitle".localized)
                                    .font(.subheadline)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                            }
                        }
                        .padding(.top, 40)
                        
                        // Form Inputs
                        VStack(spacing: 20) {
                            // Title Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_title".localized)
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $title, prompt: Text("placeholder_bundle_title".localized).foregroundColor(.white.opacity(0.3)))
                                    .padding()
                                    .background(Color(hex: "1C1C1E"))
                                    .cornerRadius(10)
                                    .foregroundStyle(.white)
                            }
                            
                            // Note Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_note_optional".localized)
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $note, prompt: Text("placeholder_note".localized).foregroundColor(.white.opacity(0.3)))
                                    .padding()
                                    .background(Color(hex: "1C1C1E"))
                                    .cornerRadius(10)
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.horizontal, 24)
                        
                        // Create Button
                        Button {
                            Task {
                                if await viewModel.createBundle(title: title, note: note) {
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isLoading {
                                    ProgressView()
                                        .tint(.black)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16, weight: .bold))
                                    
                                    Text("create_bundle".localized)
                                        .font(.system(size: 16, weight: .bold))
                                }
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.white)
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
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
