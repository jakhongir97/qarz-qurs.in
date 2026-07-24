import SwiftUI

struct SelectLendersView: View {
    let members: [GroupMember]
    @Binding var selectedMemberIds: Set<Int>
    @Binding var customAmountInputs: [Int: String]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    // Taps land on a staged copy so Cancel — and a swipe-down, which never
    // reaches a button — discard exactly what Done would have committed.
    @State private var stagedSelection: Set<Int> = []
    @State private var stagedCustomAmounts: [Int: String] = [:]
    @State private var hasStagedInitialState = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private func stageInitialStateIfNeeded() {
        guard !hasStagedInitialState else { return }
        hasStagedInitialState = true
        stagedSelection = selectedMemberIds
        stagedCustomAmounts = customAmountInputs
    }

    private func toggle(_ userId: Int) {
        if stagedSelection.contains(userId) {
            stagedSelection.remove(userId)
            stagedCustomAmounts.removeValue(forKey: userId)
        } else {
            stagedSelection.insert(userId)
        }
    }

    private func commitAndDismiss() {
        selectedMemberIds = stagedSelection
        customAmountInputs = stagedCustomAmounts
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if members.isEmpty {
                    AppEmptyState(
                        systemImage: "person.2.slash",
                        title: "no_members_available_title".localized,
                        subtitle: "add_members_first".localized
                    )
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    .appScreenGutter()
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                                if index > 0 {
                                    AppRowSeparator(
                                        leadingInset: AppRowSeparator.textColumnInset(
                                            rowPadding: 0,
                                            glyphSize: AppIconSize.medium,
                                            gap: AppSpacing.medium
                                        )
                                    )
                                }

                                CreateDebtLenderRow(
                                    member: member,
                                    isSelected: stagedSelection.contains(member.userId),
                                    palette: palette
                                ) {
                                    toggle(member.userId)
                                }
                            }
                        }
                        .padding(.horizontal, AppSpacing.medium)
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                        .appScreenGutter(top: true)
                        .padding(.bottom, AppSpacing.xLarge)
                    }
                }
            }
            .navigationTitle("select_lenders_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    // Deselecting everyone is a legitimate outcome; the parent
                    // form is what refuses to submit an empty selection.
                    Button("done".localized, action: commitAndDismiss)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
            .onAppear(perform: stageInitialStateIfNeeded)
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
                AppAvatar(name: presentation.displayName)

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
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
            }
            .padding(.vertical, AppSpacing.small)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
