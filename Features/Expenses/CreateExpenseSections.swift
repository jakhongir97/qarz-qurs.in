import SwiftUI

struct CreateExpenseFormSection: View {
    @Binding var draft: CreateGroupExpenseDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    var focusedField: FocusState<CreateExpenseView.FocusField?>.Binding
    @State private var showsOptions = false

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            CreateExpenseDraftField(
                title: "title".localized,
                placeholder: "placeholder_dinner".localized,
                text: $draft.title,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField,
                isTitleField: true
            )

            CreateExpenseDraftField(
                title: "planned_amount".localized,
                placeholder: "0",
                text: $draft.amount,
                currencyCode: draft.currencyCode,
                palette: palette,
                keyboard: .decimalPad,
                showCurrency: true,
                focusedField: focusedField
            )

            // How the amount is split is a core decision, not a secondary
            // option — keep the Equal/Custom picker always visible, directly
            // above the participants/custom-shares area it controls.
            CreateExpenseSplitPicker(
                selection: $draft.splitType,
                palette: palette
            )

            DisclosureGroup(isExpanded: $showsOptions) {
                VStack(spacing: AppSpacing.large) {
                    CreateExpenseCurrencyPicker(
                        selection: $draft.currencyCode,
                        options: currencyOptions,
                        palette: palette
                    )

                    CreateExpenseDraftField(
                        title: "label_period".localized,
                        placeholder: "placeholder_period".localized,
                        text: $draft.period,
                        currencyCode: draft.currencyCode,
                        palette: palette,
                        focusedField: focusedField
                    )

                    AppDueDateField(
                        title: "label_due_date".localized,
                        isoDate: $draft.dueDate,
                        titleColor: palette.textSecondary
                    )
                }
                .padding(.top, AppSpacing.large)
            } label: {
                Label("label_more_options".localized, systemImage: "slider.horizontal.3")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .tint(AppColors.primary)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
    }
}

struct CreateExpenseParticipantsSection: View {
    let selectableMembers: [GroupMember]
    let selectedMemberIds: Set<Int>
    let isLoadingMembers: Bool
    let membersLoadError: String?
    let memberNamesById: [Int: String]
    var perPersonShareText: String? = nil
    let palette: ChatPalette
    let onToggle: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("participants".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

            CreateExpenseMemberToggleRow(
                initials: "ME",
                name: "you".localized,
                subtitle: "always_included".localized,
                isSelected: true,
                isLocked: true
            )

            if isLoadingMembers && selectableMembers.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading_members".localized)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 4)
            } else if selectableMembers.isEmpty {
                Text("no_members_available".localized)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(selectableMembers) { member in
                    let presentation = CreateExpenseSectionSupport.memberPresentation(for: member)

                    // A real Button: full-row hit area plus VoiceOver
                    // button/selected semantics, unlike a bare tap gesture.
                    Button {
                        onToggle(member.userId)
                    } label: {
                        CreateExpenseMemberToggleRow(
                            initials: presentation.initials,
                            name: memberNamesById[member.userId] ?? presentation.displayName,
                            subtitle: member.role.title,
                            isSelected: selectedMemberIds.contains(member.userId),
                            isLocked: false
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(
                        selectedMemberIds.contains(member.userId) ? [.isSelected] : []
                    )
                }
            }

            // The split is the whole point of an expense — say what each
            // person pays before the user commits.
            if let perPersonShareText {
                Divider()
                Label(perPersonShareText, systemImage: "person.2.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let membersLoadError {
                Text(membersLoadError)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct CreateExpenseCustomSharesSection: View {
    let participantIds: [Int]
    let participantNamesById: [Int: String]
    @Binding var customShareInputs: [Int: String]
    let amountText: String
    var currencyCode: String = "UZS"
    let totalsMatch: Bool
    let palette: ChatPalette

    private var totalMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amountText), parsed > 0 else {
            return nil
        }
        return parsed
    }

    private var allocatedMinor: Int {
        participantIds
            .compactMap { participantId in
                customShareInputs[participantId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
            }
            .reduce(0, +)
    }

    // Live running total so the user never has to sum shares in their head
    // and only learn about a mismatch from the red error after the fact.
    private var allocationSummaryText: String? {
        guard let totalMinor else { return nil }
        return String(
            format: "split_allocated_of_total".localized,
            MoneyCodec.currencyString(fromMinorUnits: allocatedMinor, code: currencyCode),
            MoneyCodec.currencyString(fromMinorUnits: totalMinor, code: currencyCode)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("custom_shares".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

            ForEach(participantIds, id: \.self) { participantId in
                CreateExpenseCustomShareRow(
                    displayName: participantNamesById[participantId]
                        ?? String(format: "user_format".localized, "\(participantId)"),
                    amountText: Binding(
                        get: { customShareInputs[participantId] ?? "" },
                        set: { customShareInputs[participantId] = $0 }
                    ),
                    palette: palette
                )
            }

            if let allocationSummaryText {
                Text(allocationSummaryText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
            }

            if !totalsMatch && !amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("error_custom_shares_total".localized)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct CreateExpenseCustomShareRow: View {
    let displayName: String
    @Binding var amountText: String
    let palette: ChatPalette

    var body: some View {
        HStack(spacing: 8) {
            Text(displayName)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer()
            TextField("0", text: $amountText)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
                .keyboardType(.decimalPad)
                .frame(width: 124)
        }
    }
}
