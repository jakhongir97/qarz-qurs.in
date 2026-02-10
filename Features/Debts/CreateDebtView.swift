
import SwiftUI

struct CreateDebtView: View {
    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    let members: [GroupMember]
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    
    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var selectedMemberIds: Set<Int> = []
    @State private var showMemberSelection = false
    
    // Filter out current user from lenders
    var availableLenders: [GroupMember] {
        members.filter { $0.userId != appState.currentUser?.id }
    }
    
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
                            
                            Image(systemName: "banknote.fill")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.top, 40)
                        
                        VStack(spacing: 8) {
                            Text("Create Debt")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.white)
                            
                            Text("Borrow money from group members")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                        }
                        
                        // Form Inputs
                        VStack(spacing: 20) {
                            // Title Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("TITLE")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $title, prompt: Text("Enter debt title").foregroundColor(.white.opacity(0.3)))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(18)
                                    .background(AppColors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            
                            // Amount Input
                            VStack(alignment: .leading, spacing: 8) {
                                Text("TARGET AMOUNT (UZS)")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                TextField("", text: $amount, prompt: Text("0").foregroundColor(.white.opacity(0.3)))
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(18)
                                    .background(AppColors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .keyboardType(.decimalPad)
                            }
                            
                            // Lenders Selection
                            VStack(alignment: .leading, spacing: 8) {
                                Text("LENDERS (WHO WILL LEND YOU MONEY)")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                Button {
                                    showMemberSelection = true
                                } label: {
                                    HStack {
                                        if selectedMemberIds.isEmpty {
                                            Text("Select lenders")
                                                .foregroundStyle(.white.opacity(0.3))
                                        } else {
                                            Text("\(selectedMemberIds.count) lender(s) selected")
                                                .foregroundStyle(.white)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(Color(hex: "8E8E93"))
                                    }
                                    .font(.system(size: 17, weight: .medium))
                                    .padding(18)
                                    .background(AppColors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        
                        // Create Button
                        Button {
                            Task {
                                if let userId = appState.currentUser?.id {
                                    if await viewModel.createDebt(
                                        title: title, 
                                        amount: amount, 
                                        borrowerId: userId,
                                        lenderIds: Array(selectedMemberIds)
                                    ) {
                                        dismiss()
                                    }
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
                                    
                                    Text("Create Debt")
                                        .font(.system(size: 17, weight: .bold))
                                }
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .opacity(isFormValid ? 1.0 : 0.5)
                        }
                        .disabled(!isFormValid || viewModel.isLoading)
                        .padding(.horizontal, 24)
                        
                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.system(size: 14))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 24)
                        }
                        
                        Spacer()
                    }
                }
            }
            .navigationTitle("New Debt")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showMemberSelection) {
                SelectLendersView(
                    members: availableLenders,
                    selectedMemberIds: $selectedMemberIds,
                    amount: amount
                )
            }
        }
    }
    
    var isFormValid: Bool {
        !title.isEmpty && !amount.isEmpty && !selectedMemberIds.isEmpty
    }
}

// MARK: - Select Lenders Sheet

struct SelectLendersView: View {
    let members: [GroupMember]
    @Binding var selectedMemberIds: Set<Int>
    let amount: String
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    if members.isEmpty {
                        ContentUnavailableView {
                            Label("No Members", systemImage: "person.2")
                        } description: {
                            Text("Add members to the group first")
                        }
                        .foregroundStyle(.white)
                    } else {
                        ScrollView {
                            VStack(spacing: 12) {
                                ForEach(members) { member in
                                    Button {
                                        if selectedMemberIds.contains(member.userId) {
                                            selectedMemberIds.remove(member.userId)
                                        } else {
                                            selectedMemberIds.insert(member.userId)
                                        }
                                    } label: {
                                        HStack {
                                            // Avatar
                                            Circle()
                                                .fill(AppColors.surface)
                                                .frame(width: 44, height: 44)
                                                .overlay(
                                                    Text(String(member.userId))
                                                        .font(.system(size: 16, weight: .bold))
                                                        .foregroundStyle(.white)
                                                )
                                            
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(member.fullName?.isEmpty == false ? member.fullName! : "User #\(member.userId)")
                                                    .font(.system(size: 16, weight: .semibold))
                                                    .foregroundStyle(.white)
                                                
                                                Text(member.role.title)
                                                    .font(.system(size: 13))
                                                    .foregroundStyle(Color(hex: "8E8E93"))
                                            }
                                            
                                            Spacer()
                                            
                                            if selectedMemberIds.contains(member.userId) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 24))
                                                    .foregroundStyle(.white)
                                            } else {
                                                Circle()
                                                    .stroke(Color(hex: "8E8E93"), lineWidth: 2)
                                                    .frame(width: 24, height: 24)
                                            }
                                        }
                                        .padding(16)
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                    }
                                }
                            }
                            .padding(24)
                        }
                    }
                }
            }
            .navigationTitle("Select Lenders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                    .disabled(selectedMemberIds.isEmpty)
                }
                
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color(hex: "8E8E93"))
                }
            }
        }
    }
}
