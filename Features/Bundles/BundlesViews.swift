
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
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.bundles.isEmpty {
                VStack(spacing: 12) {
                    Text("no_bundles_found".localized)
                        .foregroundStyle(AppColors.muted)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 15) {
                        ForEach(viewModel.bundles) { bundle in
                            NavigationLink(destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)) {
                                BundleRow(bundle: bundle)
                            }
                            .buttonStyle(.plain)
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
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.success.opacity(0.22))
                    .frame(width: 42, height: 42)
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.success)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(bundle.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                
                if let note = bundle.note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            
            Text(bundle.status.title.capitalized)
                .font(.system(size: 11, weight: .bold))
                .fontWeight(.bold)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(AppColors.success.opacity(0.16))
                .cornerRadius(8)
                .foregroundStyle(AppColors.success)
        }
        .padding(14)
        .liquidCardStyle(accent: AppColors.success, cornerRadius: 18)
    }
}
