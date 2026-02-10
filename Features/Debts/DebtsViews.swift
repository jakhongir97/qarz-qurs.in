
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
            AppColors.background.ignoresSafeArea()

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
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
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
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 42, height: 42)
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(statusColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(debt.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                
                Text(debt.status.title.capitalized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                if let amount = debt.finalizedAmount ?? debt.targetAmount {
                    Text(MoneyCodec.minorUnits(fromMajorString: amount).map { MoneyCodec.currencyString(fromMinorUnits: $0) } ?? amount)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(statusColor)
                } else if let perMember = debt.perMemberAmount {
                    let text = MoneyCodec.minorUnits(fromMajorString: perMember)
                        .map { "\(MoneyCodec.currencyString(fromMinorUnits: $0)) / person" }
                        ?? "\(perMember) / person"
                    Text(text)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(statusColor)
                }
                
                Text(debt.mode.title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .liquidCardStyle(accent: statusColor, cornerRadius: 18)
    }

    private var statusColor: Color {
        debt.status == .active ? .blue : .secondary
    }
}
