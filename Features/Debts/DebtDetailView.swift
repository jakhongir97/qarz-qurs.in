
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
                    .tint(.white)
            } else if let debt = viewModel.selectedDebt {
                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        VStack(spacing: 12) {
                            Text(debt.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.white)
                            
                            // Status Badge
                            Text(debt.status.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(statusColor(debt.status))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(statusColor(debt.status).opacity(0.2))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            
                            if let target = debt.targetAmount {
                                Text("\(target) UZS")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.top, 20)
                        
                        // Funding Progress
                        VStack(alignment: .leading, spacing: 16) {
                            Text("FUNDING PROGRESS")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))
                            
                            // Calculate total contributed
                            let totalContributed = (debt.contributions ?? []).reduce(0.0) { $0 + $1.amount }
                            let target = Double(debt.targetAmount ?? "0") ?? 1.0
                            let progress = min(totalContributed / max(target, 1.0), 1.0)
                            
                            VStack(spacing: 8) {
                                ProgressView(value: progress)
                                    .tint(.white)
                                
                                HStack {
                                    Text("\(Int(totalContributed))")
                                        .font(.system(size: 13, weight: .medium))
                                    Spacer()
                                    Text("\(Int(target))")
                                        .font(.system(size: 13, weight: .medium))
                                }
                                .foregroundStyle(Color(hex: "8E8E93"))
                            }
                        }
                        .padding(20)
                        .background(AppColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .padding(.horizontal, 24)
                        
                        // Contributions List
                        if let contributions = debt.contributions, !contributions.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("CONTRIBUTIONS")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                    .padding(.horizontal, 24)
                                
                                VStack(spacing: 12) {
                                    ForEach(contributions) { contribution in
                                        HStack {
                                            Image(systemName: "person.circle.fill")
                                                .font(.system(size: 24))
                                                .foregroundStyle(Color(hex: "8E8E93"))
                                            
                                            Text("User #\(contribution.payerId)")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(.white)
                                            
                                            Spacer()
                                            
                                            Text("+\(Int(contribution.amount))")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(.green)
                                        }
                                        .padding(16)
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 20))
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        }
                        
                        // Action Buttons
                        VStack(spacing: 12) {
                            if debt.status == .open {
                                Button {
                                    showContributeSheet = true
                                } label: {
                                    Text("Contribute Funds")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 56)
                                        .background(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                }
                                
                                Button {
                                    Task { await viewModel.finalizeFunding(debtId: debt.id) }
                                } label: {
                                    Text("Finalize Funding")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                            } else if debt.status == .active {
                                Button {
                                    showContributeSheet = true
                                } label: {
                                    Text("Repay Debt")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 56)
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 40)
                    }
                }
            } else {
                Text("Debt not found")
                    .foregroundStyle(Color(hex: "8E8E93"))
            }
        }
        .navigationTitle("Debt Details")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task { await viewModel.fetchDebtDetails(debtId: debtId) }
        }
        .sheet(isPresented: $showContributeSheet) {
            NavigationStack {
                ZStack {
                    AppColors.background.ignoresSafeArea()
                    
                    VStack(spacing: 24) {
                        TextField("Amount", text: $contributionAmount)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(18)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .keyboardType(.decimalPad)
                        
                        Button {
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
                        } label: {
                            Text("Submit")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        
                        Spacer()
                    }
                    .padding(24)
                }
                .navigationTitle(viewModel.selectedDebt?.status == .open ? "Contribute" : "Repay")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            showContributeSheet = false
                        }
                        .foregroundStyle(Color(hex: "8E8E93"))
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
    
    func statusColor(_ status: DebtStatus) -> Color {
        switch status {
        case .open: return .orange
        case .active: return .blue
        case .settled: return .green
        case .cancelled: return .gray
        }
    }
}
