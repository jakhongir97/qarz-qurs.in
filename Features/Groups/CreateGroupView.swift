
import SwiftUI

struct CreateGroupView: View {
    @ObservedObject var viewModel: GroupsViewModel
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var title: String = ""
    @State private var description: String = ""

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }
    
    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()
                
                ScrollView {
                    VStack(spacing: 40) {
                        // Header Icon
                        ZStack {
                            RoundedRectangle(cornerRadius: 24)
                                .fill(palette.surfaceAlt)
                                .frame(width: 80, height: 80)
                            
                            Image(systemName: "person.3.fill")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(.top, 40)
                        
                        VStack(spacing: 8) {
                            Text("Create New Group")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)
                            
                            Text("Split expenses with friends")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        
                        // Form Inputs
                        VStack(spacing: 20) {
                            // Group Name
                            VStack(alignment: .leading, spacing: 8) {
                                Text("GROUP NAME")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                
                                TextField("", text: $title, prompt: Text("Enter group name").foregroundColor(palette.textSecondary))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(18)
                                    .background(palette.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            
                            // Description
                            VStack(alignment: .leading, spacing: 8) {
                                Text("DESCRIPTION (OPTIONAL)")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                
                                TextField("", text: $description, prompt: Text("Add a description").foregroundColor(palette.textSecondary), axis: .vertical)
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(3...5)
                                    .padding(18)
                                    .background(palette.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }
                        .padding(.horizontal, 24)
                        
                        // Create Button
                        Button {
                            Task {
                                if await viewModel.createGroup(title: title, description: description) {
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
                                    
                                    Text("Create Group")
                                        .font(.system(size: 17, weight: .bold))
                                }
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .opacity(title.isEmpty ? 0.5 : 1.0)
                            .shadow(
                                color: (colorScheme == .dark ? Color.white : Color.black).opacity(title.isEmpty ? 0 : 0.15),
                                radius: 20,
                                x: 0,
                                y: 10
                            )
                        }
                        .disabled(title.isEmpty || viewModel.isLoading)
                        .padding(.horizontal, 24)
                        
                        Spacer()
                    }
                }
            }
            .navigationTitle("New Group")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
