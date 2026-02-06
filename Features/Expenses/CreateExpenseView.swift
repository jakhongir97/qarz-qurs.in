
import SwiftUI

struct CreateExpenseView: View {
    let groupId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    var members: [GroupMember] = [] 
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    
    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var splitType: SplitType = .equal
    @State private var selectedMemberIds: Set<Int> = []
    
    var body: some View {
        ZStack {
            AppColors.backgroundDark.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // Amount Input
                    VStack(spacing: 8) {
                        TextField("0", text: $amount)
                            .font(.system(size: 72, weight: .black))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .keyboardType(.decimalPad)
                            .overlay(
                                Text("$")
                                    .font(.system(size: 40, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.5))
                                    .offset(x: -80)
                                , alignment: .center
                            )
                    }
                    .padding(.vertical, 40)
                    
                    // Reason Block
                    VStack(spacing: 12) {
                        HStack {
                            Text("Reason")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            TextField("Select", text: $title)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.trailing)
                                .submitLabel(.done)
                        }
                        .padding(20)
                        .background(AppColors.surfaceHighlight)
                        .cornerRadius(20)
                    }
                    
                    // Split Type
                    HStack {
                        Text("Split type")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Menu {
                            Picker("Split Type", selection: $splitType) {
                                ForEach(SplitType.allCases, id: \.self) { type in
                                    Text(type.title).tag(type)
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(splitType.title.capitalized)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Color.gray)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color.gray)
                            }
                        }
                    }
                    .padding(20)
                    .background(AppColors.surfaceHighlight)
                    .cornerRadius(20)
                    
                    // Members Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("WHO'S INVOLVED?")
                            .font(.system(size: 14, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(Color.gray)
                            .padding(.leading, 8)
                        
                        VStack(spacing: 12) {
                            MemberToggleRow(initials: "ME", name: "You", isSelected: true, color: .white, textColor: .black)
                            
                            ForEach(members) { member in
                                let displayName = member.fullName?.isEmpty == false ? member.fullName! : "User \(member.userId)"
                                MemberToggleRow(initials: initials(from: displayName), name: displayName, isSelected: selectedMemberIds.contains(member.userId), color: Color(hex: "27272a"), textColor: .white)
                                    .onTapGesture {
                                        if selectedMemberIds.contains(member.userId) {
                                            selectedMemberIds.remove(member.userId)
                                        } else {
                                            selectedMemberIds.insert(member.userId)
                                        }
                                    }
                            }
                            
                            if members.isEmpty {
                                MemberToggleRow(initials: "AA", name: "Alice Anderson", isSelected: true, color: Color(hex: "27272a"), textColor: .white)
                                MemberToggleRow(initials: "BW", name: "Bob Williams", isSelected: false, color: Color(hex: "27272a"), textColor: .white)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 120)
            }
            
            // Create Button
            VStack {
                Spacer()
                Button {
                    Task {
                        let currentUserId = appState.currentUser?.id
                        var participantIds = Array(selectedMemberIds)
                        if let currentUserId, !participantIds.contains(currentUserId) {
                            participantIds.append(currentUserId)
                        }

                        if await viewModel.createExpense(
                            title: title,
                            amount: amount,
                            splitType: splitType,
                            participants: participantIds
                        ) {
                            dismiss()
                        }
                    }
                } label: {
                    Text("CREATE")
                        .font(.system(size: 16, weight: .black))
                        .tracking(2)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(Color.white)
                        .cornerRadius(30)
                        .shadow(color: .white.opacity(0.1), radius: 20, x: 0, y: 10)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
                .disabled(title.isEmpty || amount.isEmpty || viewModel.isLoading)
                .opacity(title.isEmpty || amount.isEmpty ? 0.6 : 1)
            }
        }
        .navigationTitle("New Expense")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .foregroundStyle(.white)
            }
        }
    }
}

// MARK: - Components (Kept same)

struct MemberToggleRow: View {
    let initials: String
    let name: String
    let isSelected: Bool
    let color: Color
    let textColor: Color
    
    var body: some View {
        HStack {
            HStack(spacing: 16) {
                Circle()
                    .fill(color)
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text(initials)
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(textColor)
                    )
                
                Text(name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.gray, lineWidth: 2)
                    .frame(width: 24, height: 24)
                
                if isSelected {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white)
                        .frame(width: 24, height: 24)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(.black)
                }
            }
        }
        .padding(16)
        .background(AppColors.surfaceHighlight)
        .cornerRadius(20)
    }
}

private func initials(from name: String) -> String {
    let words = name.split(separator: " ")
    if let first = words.first?.first {
        if words.count > 1, let second = words.last?.first {
            return "\(first)\(second)".uppercased()
        }
        return String(first).uppercased()
    }
    return "?"
}
