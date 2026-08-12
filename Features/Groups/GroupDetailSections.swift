import SwiftUI

struct GroupDetailContent: View {
    let groupId: Int
    let snapshot: GroupProfileSnapshot
    let members: [GroupMember]
    let isRefreshing: Bool
    let errorMessage: String?
    /// The typed failure `errorMessage` was resolved from. It travels as its own
    /// parameter rather than being read back off `groupViewModel`, so the sentence
    /// and the status the banner obeys are always the same failure's.
    var errorPayload: APIErrorPayload? = nil
    /// Owner-only, and only while the group is active — the exact gate
    /// `GroupPolicy::archive` applies to `POST /groups/{group}/members`
    /// (wepay dev, app/Http/Policies/GroupPolicy.php:23-27, reached from
    /// AddGroupMemberController.php:25). Defaults to false so a call site that has
    /// not worked out who is looking fails closed rather than into a 403 whose body
    /// carries no `code` and therefore reads as "check your connection".
    var canAddMembers: Bool = false
    let groupViewModel: GroupDetailViewModel
    var onRetry: (() -> Void)? = nil
    /// Opening a 1:1 chat from a member row. Until this existed there was no route
    /// anywhere from a group member to a direct chat — which is the action the
    /// group debt form used to instruct people to take.
    var currentUserId: Int? = nil
    var openingPairMemberId: Int? = nil
    var pairErrorMemberId: Int? = nil
    var pairErrorMessage: String? = nil
    var onSelectMember: ((GroupMember) -> Void)? = nil
    /// §11.4: owner/admin management. Fails closed like `canAddMembers`.
    var canManageGroup: Bool = false
    var onRename: (() -> Void)? = nil
    var onRemoveMember: ((GroupMember) -> Void)? = nil
    /// The per-row explanation for a refused removal — the 409 is an answer
    /// ("Aktiv qarzlari bor — avval yoping"), not a failure toast.
    var removeErrorMemberId: Int? = nil
    var removeErrorMessage: String? = nil

    var body: some View {
        VStack(spacing: AppSpacing.xxLarge) {
            // The refresh indicator rides on the hero instead of being a card
            // in the flow: a passive status must never push the rows the user
            // is reading down and then snap them back.
            GroupProfileHeaderCard(snapshot: snapshot, isRefreshing: isRefreshing)

            if let errorMessage, !errorMessage.isEmpty {
                // One error grammar app-wide: message in primary ink, colour on
                // the icon only, recovery offered in place.
                AppErrorBanner(message: errorMessage, onRetry: onRetry, serverError: errorPayload)
            }

            // §11.4: renaming is filing, offered where the name is read.
            if canManageGroup, let onRename {
                Button(action: onRename) {
                    Label("group_rename_action".localized, systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            AppSectionHeader(
                title: "label_members".localized,
                // An empty group already says "no members yet" inside the
                // card; a "0 people" subtitle would state the same fact twice.
                subtitle: members.isEmpty
                    ? nil
                    : GroupCountCopy.membersInGroup(snapshot.memberCount)
            )

            LazyVStack(spacing: 0) {
                // Adding people is the reason the OWNER opens this screen, so for
                // them the action lives here permanently instead of only inside the
                // empty branch or behind the chat's ellipsis menu. `canAddMembers`
                // already folds in the archived check the server also makes.
                if canAddMembers {
                    NavigationLink(
                        destination: AddMembersView(groupId: groupId, groupViewModel: groupViewModel)
                    ) {
                        GroupProfileAddMembersRow()
                    }
                    .buttonStyle(.plain)

                    if !members.isEmpty {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                        )
                    }
                }

                if members.isEmpty {
                    AppEmptyState(
                        systemImage: "person.3",
                        title: "label_no_members_yet".localized,
                        subtitle: "subtitle_no_members_yet".localized
                    )
                } else {
                    ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                        memberRow(for: member)

                        if let removeErrorMessage, removeErrorMemberId == member.userId {
                            // The 409's sentence belongs under the row it
                            // answers, in explanation ink, not error red.
                            Text(removeErrorMessage)
                                .font(.footnote)
                                .foregroundStyle(AppColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, AppSpacing.medium)
                                .padding(.bottom, AppSpacing.small)
                        }

                        if let pairErrorMessage, pairErrorMemberId == member.userId {
                            // The failure belongs under the row that produced it,
                            // not in a page-level banner above the whole roster.
                            Text(pairErrorMessage)
                                .font(.footnote)
                                .foregroundStyle(AppColors.error)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, AppSpacing.medium)
                                .padding(.bottom, AppSpacing.small)
                        }

                        if index < members.count - 1 {
                            AppRowSeparator(
                                leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                            )
                        }
                    }
                }
            }
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
        .appScreenGutter(top: true)
        .padding(.bottom, AppSpacing.xxLarge)
    }

    /// §11.4: removal, owner/admin only, never yourself (leaving is its own
    /// flow), never the owner, and never a row that has already left.
    ///
    /// The departed rows are on this list on purpose, dimmed, as history — but
    /// §0.0.20 says a user who is not in the group "404s at the router", so
    /// offering Remove on one is offering a control whose only possible answer is
    /// "they are not here". The view model still handles that 404 as an outcome,
    /// for the row that goes stale while this screen is open.
    ///
    /// The menu is ATTACHED only where it would have something in it. A
    /// `.contextMenu` whose builder evaluates to nothing still arms the long
    /// press, so every ordinary member got a half-second press on every row that
    /// resolved to an empty nothing.
    @ViewBuilder
    private func memberRow(for member: GroupMember) -> some View {
        let row = GroupProfileMemberRow(
            member: member,
            isOpeningChat: openingPairMemberId == member.userId,
            // Yourself is not someone you can hold a 1:1 with, and a departed
            // row is history rather than a live person.
            onTap: member.userId == currentUserId
                ? nil
                : onSelectMember.map { handler in { handler(member) } }
        )

        if canManageGroup,
           member.userId != currentUserId,
           member.role != .owner,
           // Only a POSITIVELY departed row loses the control: an omitted status
           // decodes to nil, and hiding removal on that would strand an owner
           // against a payload shape rather than against a fact.
           member.status != .left, member.status != .removed,
           let onRemoveMember {
            row.contextMenu {
                Button(role: .destructive) {
                    onRemoveMember(member)
                } label: {
                    Label("group_remove_member_action".localized, systemImage: "person.badge.minus")
                }
            }
        } else {
            row
        }
    }
}

/// Persistent entry into the member picker, shaped like a member row so the
/// card reads as one list.
private struct GroupProfileAddMembersRow: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: AppSpacing.medium) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                Image(systemName: "person.badge.plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppColors.primary)
                    .symbolRenderingMode(.hierarchical)
            }
            .accessibilityHidden(true)

            Text("button_invite_members".localized)
                .font(.headline.weight(.semibold))
                .foregroundStyle(AppColors.primary)
                // A long localized invite label ("Пригласить участников")
                // shrinks a touch before it ever wraps beside the chevron.
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: AppSpacing.small)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        .contentShape(Rectangle())
    }
}

/// Loading placeholder shaped like the loaded profile — hero card block, a
/// section-header bar, and member row capsules — sharing the skeleton
/// vocabulary of `BundleDetailLoadingSkeleton`.
struct GroupDetailLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.xxLarge) {
            RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                .fill(AppColors.primary.opacity(0.88))
                .frame(height: 280)

            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .fill(palette.surfaceAlt)
                .frame(width: 148, height: 26)

            VStack(spacing: AppSpacing.medium) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(height: 64)
                }
            }
        }
        .appScreenGutter(top: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(isDimmed ? 0.6 : 1)
        // WCAG 2.3.3: a forever-looping shimmer becomes a still, redacted
        // skeleton under Reduce Motion, matching MoneyChatLoadingSkeleton.
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}

private struct GroupProfileHeaderCard: View {
    let snapshot: GroupProfileSnapshot
    var isRefreshing: Bool = false

    var body: some View {
        // The one dominant inverse financial surface of the screen — same
        // grammar as the Home hero: primary fill, onPrimary content. Light
        // mode gets the signature near-black anchor; dark mode gets the
        // inverse white card, so the boundary survives in both themes.
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            HStack(alignment: .center, spacing: AppSpacing.medium) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.onPrimary)
                    .frame(width: AppIconSize.large, height: AppIconSize.large)
                    .overlay {
                        Text(snapshot.initials)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppColors.primary)
                    }

                // The nav bar already carries the group name; in the card it
                // is a compact identity row so the money stays the headline.
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(2)

                    // No label at all for a status this build does not know
                    // (handoff §19.1).
                    if let statusText = snapshot.statusText {
                        Label(
                            statusText,
                            systemImage: snapshot.isArchived ? "archivebox" : "checkmark.circle.fill"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        // The status glyph bounces when the group flips to archived,
                        // so the state change registers instead of silently swapping.
                        .modifier(GroupStatusSymbolBounce(value: snapshot.isArchived))
                    }

                    Text(String(format: "label_created_format".localized, snapshot.createdAtText))
                        .font(.caption)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                }

                Spacer(minLength: AppSpacing.small)
            }

            if let description = snapshot.description {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 4) {
                if snapshot.hasActivity {
                    // Direction in words above the figure: a hyphen-minus is
                    // the easiest cue on the screen to miss, and owe vs. owed
                    // is the single most important fact in a debt ledger.
                    Text(snapshot.netDirectionText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(snapshot.netText)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        // The hero net figure rolls when a refresh moves the
                        // balance, matching the Home total.
                        .numericMoney(snapshot.netText)
                } else {
                    // A group nothing has happened in yet gets a fresh start,
                    // not "Settled" in ledger type: nothing was ever owed, so
                    // nothing could have been resolved.
                    Text("label_no_shared_money_yet".localized)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("subtitle_group_no_activity_yet".localized)
                        .font(.footnote)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            if snapshot.hasActivity {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.xLarge) {
                        GroupProfileMetric(title: "label_total_spent".localized, value: snapshot.totalSpendText)
                        GroupProfileMetric(title: "label_members".localized, value: "\(snapshot.memberCount)")
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        GroupProfileMetric(title: "label_total_spent".localized, value: snapshot.totalSpendText)
                        GroupProfileMetric(title: "label_members".localized, value: "\(snapshot.memberCount)")
                    }
                }

                // Plural-aware counts: lowercasing a standalone noun produced
                // "1 expenses" in English and the wrong case in Russian.
                Text("\(GroupCountCopy.expenses(snapshot.expenseCount))  ·  \(GroupCountCopy.openDebts(snapshot.openDebtsCount))  ·  \(GroupCountCopy.bundles(snapshot.bundleCount))")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // Only the fact that carries information before anything has
                // happened: who is here. A row of zeros says nothing three
                // times over.
                GroupProfileMetric(title: "label_members".localized, value: "\(snapshot.memberCount)")
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        .overlay(alignment: .topTrailing) {
            if isRefreshing {
                ProgressView()
                    .tint(AppColors.onPrimary)
                    .padding(AppSpacing.medium)
                    .accessibilityLabel("group_profile_refreshing".localized)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct GroupProfileMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.72))
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // Total-spent and member-count metrics roll on refresh instead
                // of hard-cutting to the new figure.
                .numericMoney(value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Bounces a status symbol when the archived state flips. Gated to iOS 17,
/// where `.symbolEffect(.bounce, value:)` lands; a no-op on older systems.
private struct GroupStatusSymbolBounce: ViewModifier {
    let value: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.appSymbolBounce(value)
        } else {
            content
        }
    }
}

private struct GroupProfileMemberRow: View {
    let member: GroupMember
    var isOpeningChat: Bool = false
    /// `nil` for rows that cannot open a chat — yourself, and any caller that does
    /// not offer the action.
    var onTap: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let onTap {
            // A real Button, so the whole row is the hit area and VoiceOver reads
            // it as an action rather than as static text.
            Button(action: onTap) {
                row
            }
            .buttonStyle(.plain)
            .disabled(isOpeningChat)
        } else {
            row
        }
    }

    private var row: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let presentation = GroupMemberPresentation(member: member)

        return HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: presentation.displayName, size: AppIconSize.medium)

            VStack(alignment: .leading, spacing: 3) {
                Text(presentation.displayName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(presentation.roleText)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            // Identity owns the row's width: a long localized status must
            // truncate rather than crush the name into a vertical letter-stack.
            .layoutPriority(1)

            Spacer(minLength: 8)

            // Status appears only when it is exceptional. Repeating "Active"
            // on every row adds weight without adding information — and the
            // hero already uses that word for the group's own state.
            if let statusText = presentation.statusText {
                Text(statusText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                    // A long status ("Tasdiqlash kutilmoqda") stays on one
                    // line and truncates instead of wrapping character-by-
                    // character when a long name squeezes the trailing slot.
                    .lineLimit(1)
            }

            // The row only advertises the action when it has one; a spinner while
            // `POST /pairs/with/{user}` is in flight, so a slow open is not read as
            // a dead tap.
            if isOpeningChat {
                ProgressView()
            } else if onTap != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        // People who left are kept for history but must not read as present.
        .opacity(presentation.isDeparted ? 0.5 : 1)
        .contentShape(Rectangle())
    }
}
