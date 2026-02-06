
import SwiftUI

struct DebtsListView: View {
    let groupId: Int
    let members: [GroupMember]
    @StateObject private var viewModel: DebtsViewModel
    @State private var showCreateSheet: Bool = false
    
    init(groupId: Int, members: [GroupMember]) {
        self.groupId = groupId
        self.members = members
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: .group(groupId)))
    }
    
    var body: some View {
        ZStack {
            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.debts.isEmpty {
                Text("No Debts")
                    .foregroundColor(AppColors.textSecondary)
            } else {
                List {
                    ForEach(viewModel.debts) { debt in
                        NavigationLink(destination: DebtDetailView(scope: .group(groupId), debtId: debt.id)) {
                            DebtRow(debt: debt)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showCreateSheet = true }) {
                    Image(systemName: "plus")
                        .foregroundColor(AppColors.accent)
                }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateDebtView(groupId: groupId, viewModel: viewModel, members: members)
        }
        .onAppear {
            Task {
                await viewModel.fetchDebts()
            }
        }
    }
}

struct DebtRow: View {
    let debt: Debt
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(debt.title)
                    .font(.body)
                    .foregroundColor(.primary)
                
                Text(debt.status.title.capitalized)
                    .font(.caption)
                    .foregroundColor(debt.status == .active ? AppColors.success : .secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                if let amount = debt.finalizedAmount ?? debt.targetAmount {
                    Text(amount)
                        .font(.headline)
                        .bold()
                        .foregroundColor(AppColors.success)
                } else if let perMember = debt.perMemberAmount {
                    Text("\(perMember) / person")
                        .font(.subheadline)
                        .bold()
                        .foregroundColor(AppColors.success)
                }
                
                Text(debt.mode.title)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}
