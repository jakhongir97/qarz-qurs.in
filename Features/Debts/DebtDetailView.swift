
import SwiftUI

struct DebtDetailView: View {
    let debtId: Int
    @ObservedObject var viewModel: DebtsViewModel
    @State private var contributionAmount: String = ""
    @State private var showContributeSheet: Bool = false
    
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            
            if viewModel.isLoading && viewModel.selectedDebt == nil {
                ProgressView()
            } else if let debt = viewModel.selectedDebt {
                ScrollView {
                    VStack(spacing: 20) {
                        // Header
                        VStack(spacing: 10) {
                            Text(debt.title)
                                .font(.title2)
                                .bold()
                                .foregroundColor(AppColors.textPrimary)
                            
                            Text(debt.status.title.uppercased())
                                .font(.caption)
                                .fontWeight(.bold)
                                .padding(6)
                                .background(statusColor(debt.status).opacity(0.2))
                                .foregroundColor(statusColor(debt.status))
                                .cornerRadius(4)
                            
                            if let target = debt.targetAmount {
                                Text("Target: \(target) UZS")
                                    .font(.headline)
                                    .foregroundColor(AppColors.textSecondary)
                            }
                        }
                        .padding()
                        
                        // Funding Progress (if Open or Active)
                        VStack(alignment: .leading) {
                            Text("FUNDING PROGRESS")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(AppColors.textSecondary)
                                .tracking(1.0)
                            
                            // Calculate total contributed
                            let totalContributed = (debt.contributions ?? []).reduce(0.0) { $0 + $1.amount }
                            let target = Double(debt.targetAmount ?? "0") ?? 1.0
                            let progress = min(totalContributed / max(target, 1.0), 1.0)
                            
                            ProgressView(value: progress)
                                .tint(AppColors.success)
                            
                            HStack {
                                Text("\(Int(totalContributed))")
                                Spacer()
                                Text("\(Int(target))")
                            }
                            .font(.caption)
                            .foregroundColor(AppColors.textSecondary)
                        }
                        .padding()
                        
                        // Contributions List
                        if let contributions = debt.contributions, !contributions.isEmpty {
                            VStack(alignment: .leading, spacing: 15) {
                                Text("CONTRIBUTIONS")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(AppColors.textSecondary)
                                
                                ForEach(contributions) { contribution in
                                    HStack {
                                        Image(systemName: "person.circle")
                                            .foregroundColor(AppColors.textSecondary)
                                        Text("User #\(contribution.payerId)")
                                            .foregroundColor(AppColors.textPrimary)
                                        Spacer()
                                        Text("+\(Int(contribution.amount))")
                                            .bold()
                                            .foregroundColor(AppColors.success)
                                    }
                                    .padding(.vertical, 4)
                                    Divider().background(Color.gray.opacity(0.2))
                                }
                            }
                            .padding()
                        }
                        
                        // Actions
                        if debt.status == .open {
                            Button(action: { showContributeSheet = true }) {
                                Text("Contribute Funds")
                                    .bold()
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(AppColors.primary)
                                    .foregroundColor(.black)
                                    .cornerRadius(12)
                            }
                            .padding(.horizontal)
                            
                            // If Borrower (assuming we know ID, for now just showing button to test API)
                            Button(action: {
                                Task { await viewModel.finalizeFunding(debtId: debt.id) }
                            }) {
                                Text("Finalize Funding")
                                    .bold()
                                    .foregroundColor(AppColors.primary)
                            }
                            .padding()
                        } else if debt.status == .active {
                             Button(action: { showContributeSheet = true }) {
                                Text("Repay Debt")
                                    .bold()
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(AppColors.error) // Repayment is loss of money
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                            }
                            .padding(.horizontal)
                        }
                    }
                }
            } else {
                Text("Debt not found")
                    .foregroundColor(AppColors.textSecondary)
            }
        }
        .onAppear {
            Task { await viewModel.fetchDebtDetails(debtId: debtId) }
        }
        .sheet(isPresented: $showContributeSheet) {
            NavigationStack {
                Form {
                    TextField("Amount", text: $contributionAmount)
                        .keyboardType(.decimalPad)
                    
                    Button("Submit") {
                        Task {
                             if let amount = Double(contributionAmount) {
                                if viewModel.selectedDebt?.status == .open {
                                    _ = await viewModel.contribute(debtId: debtId, amount: amount)
                                } else {
                                    _ = await viewModel.repay(debtId: debtId, amount: amount)
                                }
                                showContributeSheet = false
                                contributionAmount = ""
                             }
                        }
                    }
                }
                .navigationTitle(viewModel.selectedDebt?.status == .open ? "Contribute" : "Repay")
                .navigationBarTitleDisplayMode(.inline)
                .keyboardToolbar()
                .dismissKeyboardOnTap()
                .presentationDetents([.medium])
            }
        }
    }
    
    func statusColor(_ status: DebtStatus) -> Color {
        switch status {
        case .open: return Color.orange
        case .active: return Color.blue
        case .settled: return AppColors.success
        case .cancelled: return Color.gray
        }
    }
}
