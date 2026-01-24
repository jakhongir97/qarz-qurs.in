
import SwiftUI

struct BundlesListView: View {
    let groupId: Int
    @StateObject private var viewModel: BundlesViewModel
    @State private var showCreateSheet: Bool = false
    
    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
    }
    
    var body: some View {
        ZStack {
            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.bundles.isEmpty {
                Text("No bundles found")
                    .foregroundColor(AppColors.textSecondary)
            } else {
                ScrollView {
                    LazyVStack(spacing: 15) {
                        ForEach(viewModel.bundles) { bundle in
                            BundleRow(bundle: bundle)
                        }
                    }
                    .padding()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            Button(action: { showCreateSheet = true }) {
                Image(systemName: "plus")
                    .font(.title2)
                    .foregroundColor(.black)
                    .padding(15)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(radius: 5)
            }
            .padding(20)
            , alignment: .bottomTrailing
        )
        .sheet(isPresented: $showCreateSheet) {
            CreateBundleView(viewModel: viewModel)
        }
        .onAppear {
            Task {
                await viewModel.fetchBundles()
            }
        }
    }
}

struct BundleRow: View {
    let bundle: ExpenseBundle
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(bundle.title)
                    .font(.headline)
                    .foregroundColor(AppColors.textPrimary)
                
                if let note = bundle.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            Spacer()
            
            Text(bundle.status.title.capitalized)
                .font(.caption)
                .fontWeight(.bold)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.1))
                .cornerRadius(4)
                .foregroundColor(AppColors.textSecondary)
        }
        .padding(.vertical, 4)
    }
}
