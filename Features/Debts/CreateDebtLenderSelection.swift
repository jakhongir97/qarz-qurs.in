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
                    VStack(spacing: AppSpacing.small) {
                        Image(systemName: "person.2.slash")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        Text("no_members_available_title".localized)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("add_members_first".localized)
                            .font(.subheadline)
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(AppSpacing.xLarge)
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    .padding(.horizontal, AppSpacing.large)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                                if index > 0 {
                                    Divider()
                                        .padding(.leading, AppIconSize.medium + AppSpacing.medium)
                                }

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
                        .padding(.horizontal, AppSpacing.medium)
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                        .padding(.horizontal, AppSpacing.large)
                        .padding(.top, AppSpacing.medium)
                        .padding(.bottom, AppSpacing.xLarge)
                    }
                }
            }
            .navigationTitle("select_lenders_title".localized)
            .navigationBarTitleDisplayMode(.inline)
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
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .overlay(
                        Text(presentation.initials)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.displayName)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(member.role.title)
                        .font(.subheadline)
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
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
            }
            .padding(.vertical, AppSpacing.small)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
