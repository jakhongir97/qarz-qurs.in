import SwiftUI

struct BundleDetailView: View {
    let groupId: Int
    let bundleId: Int
    @StateObject private var viewModel: BundlesViewModel

    init(groupId: Int, bundleId: Int) {
        self.groupId = groupId
        self.bundleId = bundleId
        _viewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.selectedBundle == nil {
                ProgressView()
                    .tint(.primary)
            } else if let bundle = viewModel.selectedBundle {
                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 10) {
                            Text(bundle.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            Text(bundle.status.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(AppColors.surfaceHighlight)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            if let note = bundle.note, !note.isEmpty {
                                Text(note)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                            }
                        }
                        .padding(.top, 16)

                        BundleDetailStatRow(
                            title: "Created",
                            value: formattedDate(bundle.createdAt)
                        )

                        BundleDetailStatRow(
                            title: "Expenses",
                            value: "\(bundle.expenses?.count ?? 0)"
                        )

                        if let expenses = bundle.expenses, !expenses.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("EXPENSES")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 24)

                                VStack(spacing: 12) {
                                    ForEach(expenses) { expense in
                                        NavigationLink(destination: ExpenseDetailView(groupId: groupId, expense: expense)) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(expense.title)
                                                        .font(.system(size: 16, weight: .semibold))
                                                        .foregroundStyle(.primary)

                                                    Text(expense.status.title)
                                                        .font(.system(size: 12, weight: .medium))
                                                        .foregroundStyle(.secondary)
                                                }

                                                Spacer()

                                                Text("\(expense.totalPaid) UZS")
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(.primary)
                                            }
                                            .padding(16)
                                            .background(AppColors.surface)
                                            .clipShape(RoundedRectangle(cornerRadius: 18))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }
                    }
                    .padding(.bottom, 40)
                }
            } else {
                Text("Bundle not found")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Bundle Details")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.fetchBundleDetails(bundleId: bundleId)
        }
    }

    private func formattedDate(_ isoString: String?) -> String {
        guard let isoString else { return "—" }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else { return "—" }
        let display = DateFormatter()
        display.dateFormat = "MMM d, yyyy"
        return display.string(from: date)
    }
}

private struct BundleDetailStatRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 24)
    }
}
