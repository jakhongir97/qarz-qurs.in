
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
                        ZStack {
                            RoundedRectangle(cornerRadius: 24)
                                .fill(.white.opacity(0.1))
                                .frame(width: 80, height: 80)
                            
                            Image(systemName: "square.stack.3d.up.fill")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.top, 40)
                        
                        VStack(spacing: 8) {
                            Text("create_bundle".localized)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.white)
                            
                            Text("create_bundle_subtitle".localized)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                        }
                        
                        // Form Inputs
                        VStack(spacing: 20) {
                            // Title Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_title".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $title, prompt: Text("placeholder_bundle_title".localized).foregroundColor(.white.opacity(0.3)))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(18)
                                    .background(AppColors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            
                            // Note Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_note_optional".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $note, prompt: Text("placeholder_note".localized).foregroundColor(.white.opacity(0.3)))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(18)
                                    .background(AppColors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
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
                                        .font(.system(size: 20, weight: .bold))
                                    
                                    Text("create_bundle".localized)
                                        .font(.system(size: 17, weight: .bold))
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
