import SwiftUI

struct SelectLendersView: View {
    let members: [GroupMember]
    @Binding var selectedMemberIds: Set<Int>
    @Binding var customAmountInputs: [Int: String]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if members.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "person.2.slash")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                        Text("no_members_available_title".localized)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("add_members_first".localized)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .chatCardStyle(cornerRadius: 20)
                    .padding(.horizontal, 16)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 10) {
                            ForEach(members) { member in
                                CreateDebtLenderRow(
                                    member: member,
                                    isSelected: selectedMemberIds.contains(member.userId),
                                    palette: palette
                                ) {
                                    if selectedMemberIds.contains(member.userId) {
                                        selectedMemberIds.remove(member.userId)
                                        customAmountInputs.removeValue(forKey: member.userId)
                                    } else {
                                        selectedMemberIds.insert(member.userId)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle("select_lenders_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("done".localized) { dismiss() }
                        .disabled(selectedMemberIds.isEmpty)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct CreateDebtLenderRow: View {
    let member: GroupMember
    let isSelected: Bool
    let palette: ChatPalette
    let onTap: () -> Void

    private var presentation: CreateDebtLenderPresentation {
        CreateDebtSectionSupport.lenderPresentation(for: member)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 38, height: 38)
                    .overlay(
                        Text(presentation.initials)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(member.role.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer()

                ZStack {
                    Circle()
                        .stroke(palette.border, lineWidth: 1.5)
                        .frame(width: 22, height: 22)

                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: 22, height: 22)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppColors.background)
                    }
                }
            }
            .padding(12)
            .chatCardStyle(cornerRadius: 16)
        }
        .buttonStyle(.plain)
    }
}
