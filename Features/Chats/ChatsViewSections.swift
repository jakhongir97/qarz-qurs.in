import SwiftUI
import UIKit

struct ChatsConversationSection: View {
    let title: String
    let loadingTitle: String
    let emptyTitle: String
    let emptySubtitle: String
    let emptyButtonTitle: String
    let emptySecondaryButtonTitle: String
    let items: [ChatsConversationRowItem]
    let isLoading: Bool
    var hasLoadError: Bool = false
    var onRetry: (() -> Void)? = nil
    let emptyAction: () -> Void
    let emptySecondaryAction: () -> Void
    /// The read-tier notebook route, offered above both chat routes because
    /// those two are write-tier: nil hides it, and the card keeps the two-button
    /// shape it has always had for a verified session.
    var emptyNotebookButtonTitle: String? = nil
    var emptyNotebookAction: (() -> Void)? = nil

    /// The rows a blocked counterparty is on, split out of the main list.
    ///
    /// Handoff §13.8 is explicit that `GET /pairs` keeps sending these rows and
    /// that the client must "move it into a collapsed 'Blocked' section" rather
    /// than filter them: a debt is settled from its thread, so hiding the thread
    /// would strand real money with no way to clear it. The split is by
    /// partition, never by `filter`.
    private var blockedItems: [ChatsConversationRowItem] {
        items.filter(\.isBlocked)
    }

    private var activeItems: [ChatsConversationRowItem] {
        items.filter { !$0.isBlocked }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // A populated list needs no in-content header: the large nav title
            // already names the screen, and a bare trailing count reads as an
            // unexplained alert in a debt app. The header returns only for the
            // states that have no rows to speak for themselves.
            if items.isEmpty {
                AppSectionHeader(title: title)
            }

            if isLoading && items.isEmpty {
                ChatsLoadingSkeleton()
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(loadingTitle)
            } else if items.isEmpty, hasLoadError {
                // Never promise "no chats yet" beneath an error banner — a
                // failed load is unknown state, and it must offer retry.
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text("chats_load_failed".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let onRetry {
                        Button("retry".localized, action: onRetry)
                            .font(.headline)
                            .foregroundStyle(AppColors.primary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.large)
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else if items.isEmpty {
                // Same empty-state vocabulary as Activity, Home and the money
                // threads: tinted-circle glyph, centered title, capped subtitle.
                // Chats keeps its two routes underneath because it is where the
                // app's first conversation is actually born.
                ChatsEmptyRow(
                    title: emptyTitle,
                    subtitle: emptySubtitle,
                    buttonTitle: emptyButtonTitle,
                    secondaryButtonTitle: emptySecondaryButtonTitle,
                    action: emptyAction,
                    secondaryAction: emptySecondaryAction,
                    notebookButtonTitle: emptyNotebookButtonTitle,
                    notebookAction: emptyNotebookAction
                )
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else if !activeItems.isEmpty {
                ChatsConversationRowList(items: activeItems)
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }

            // Below the live conversations, always — a blocked thread is not an
            // error state and must not take the empty card's place. When every
            // thread is blocked the list above renders nothing and this section
            // is the whole screen, which is the honest picture.
            if !blockedItems.isEmpty {
                ChatsBlockedConversationSection(items: blockedItems)
            }
        }
    }
}

/// The rows themselves, shared by the active list and the Blocked section so the
/// two cannot drift in row anatomy, separator inset or long-press verbs.
///
/// It owns its own zoom namespace: `matchedTransitionSource` and
/// `navigationTransition(.zoom(sourceID:in:))` have to name the same namespace,
/// and a namespace declared on the parent and threaded into two sibling lists
/// would pair a source in one with a destination in the other the moment two rows
/// shared an id.
private struct ChatsConversationRowList: View {
    let items: [ChatsConversationRowItem]

    @Namespace private var zoomNamespace

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                NavigationLink(
                    destination: destinationView(for: item.destination)
                        .modifier(ChatZoomDestination(id: item.id, namespace: zoomNamespace))
                ) {
                    ChatsConversationRow(item: item)
                }
                .buttonStyle(.plain)
                // The tapped row expands into the chat on iOS 18, tying the
                // directory to the thread's context-card hero.
                .modifier(ChatZoomSource(id: item.id, namespace: zoomNamespace))
                // A long-press lifts the row and copies its balance without
                // opening the thread — the common glance-and-copy action,
                // plus the client-local mute/archive verbs for pair chats.
                .modifier(ChatsRowContextMenu(item: item))

                if index < items.count - 1 {
                    // Derived from the row's own metrics so the rule
                    // underlines the title column instead of cutting
                    // into the avatar at a magic 78pt.
                    AppRowSeparator(
                        leadingInset: AppRowSeparator.textColumnInset(
                            rowPadding: AppSpacing.large,
                            glyphSize: ChatsConversationRow.avatarBaseSize,
                            gap: AppSpacing.medium
                        )
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func destinationView(for destination: ChatsConversationDestination) -> some View {
        switch destination {
        case .pair(let pairId):
            PairChatView(pairId: pairId)
        case .group(let groupId):
            GroupDetailChatView(groupId: groupId)
        }
    }
}

/// Threads with a blocked counterparty: present, collapsed, and still openable.
///
/// This is the one place the block feature touches money, so it is the one place
/// it must not. Handoff §13.8 keeps `GET /pairs` sending the row with
/// `is_blocked: true` precisely so "an outstanding obligation" does not become
/// "unreachable and unsettleable", and the app's answer to that is a section that
/// is folded away by default but one tap from the thread, with the balances
/// intact inside it. Deleting the rows — or even hiding the amounts — would make
/// blocking a way to lose track of a debt, and a user who fears that will not use
/// the safety control at all.
private struct ChatsBlockedConversationSection: View {
    let items: [ChatsConversationRowItem]

    /// Collapsed on open. The user asked not to see these people; the section
    /// exists so the money stays reachable, not so it stays in their face.
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                AppHaptics.selection()
                // A hand-rolled disclosure has to gate its own motion; the
                // `DisclosureGroup`s elsewhere in the app get this from the
                // framework.
                withAnimation(reduceMotion ? nil : AppMotion.standard) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: AppSpacing.medium) {
                    Image(systemName: "hand.raised.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(width: AppIconSize.small, height: AppIconSize.small)
                        .background(AppColors.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("chats_blocked_section_title".localized)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)

                        // The subtitle is the section's whole argument: the
                        // conversation is muted, the ledger is not.
                        Text("chats_blocked_section_subtitle".localized)
                            .font(.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: AppSpacing.small)

                    Text("\(items.count)")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AppColors.textSecondary)

                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(AppColors.textSecondary)
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                        .accessibilityHidden(true)
                }
                .padding(AppSpacing.large)
                .frame(minHeight: AppIconSize.control)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(
                (isExpanded ? "accessibility_expanded" : "accessibility_collapsed").localized
            )
            .accessibilityHint("chats_blocked_section_hint".localized)
            .accessibilityIdentifier("chats_blocked_section_toggle")

            if isExpanded {
                AppRowSeparator(leadingInset: 0)
                ChatsConversationRowList(items: items)
            }
        }
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

/// The row's long-press verbs: copy the balance, plus the pair chat's own
/// client-local mute/archive (same store and grammar as the thread overflow;
/// groups archive server-side from their detail screen and have no local mute).
///
/// Applied as a modifier rather than inline so a row with no verbs at all keeps
/// its plain long press — an empty `.contextMenu` still lifts the row and then
/// presents nothing.
private struct ChatsRowContextMenu: ViewModifier {
    let item: ChatsConversationRowItem

    private var pairId: Int? {
        if case .pair(let pairId) = item.destination { return pairId }
        return nil
    }

    func body(content: Content) -> some View {
        if item.amountText != nil || pairId != nil {
            content.contextMenu { menuItems }
        } else {
            content
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        // Offered only when the row has an amount. The action promises a number,
        // and the old fallback to `subtitle` copied a status word — or, on a row
        // with no balance data at all, the onboarding blurb.
        if let amountText = item.amountText {
            Button {
                UIPasteboard.general.string = amountText
            } label: {
                Label("copy_amount".localized, systemImage: "doc.on.doc")
            }
        }

        if let pairId {
            if item.amountText != nil {
                Divider()
            }

            Button {
                AppHaptics.selection()
                PairChatLocalStateStore.shared.toggleMuted(for: pairId)
            } label: {
                Label(
                    item.isMuted ? "pair_menu_unmute".localized : "pair_menu_mute".localized,
                    systemImage: item.isMuted ? "bell.fill" : "bell.slash.fill"
                )
            }

            // Archiving retires the row from the active list. Un-archiving is not
            // offered here because archived rows are already hidden — it lives in
            // the thread overflow, matching the existing feature.
            Button {
                AppHaptics.selection()
                PairChatLocalStateStore.shared.setArchived(true, for: pairId)
            } label: {
                Label("pair_menu_archive".localized, systemImage: "archivebox.fill")
            }
        }
    }
}

/// iOS 18 zoom navigation transition, gated so iOS 16/17 keep the standard push.
private struct ChatZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

private struct ChatZoomDestination: ViewModifier {
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

private struct ChatsConversationRow: View {
    /// The unscaled avatar diameter. The separator inset is derived from it,
    /// so the two must read the same number.
    static let avatarBaseSize: CGFloat = 58

    let item: ChatsConversationRowItem

    // The whole avatar cluster grows with the user's text size: initials use a
    // scaling text style, so a frozen circle crowds them at the first step and
    // the pair/group badge — the only visual type cue — stays sub-legible.
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = ChatsConversationRow.avatarBaseSize
    @ScaledMetric(relativeTo: .body) private var badgeSize: CGFloat = 22

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: item.title, size: avatarSize)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: item.typeIcon)
                        // Filled glyph in a small filled disc: outline strokes are
                        // near-invisible at 22pt, and it matches the filled person
                        // metaphor used elsewhere.
                        .symbolVariant(.fill)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(width: badgeSize, height: badgeSize)
                        .background(AppColors.primary, in: Circle())
                        .overlay(Circle().stroke(AppColors.surface, lineWidth: 2))
                }
                .accessibilityHidden(true)

            // Below AppSpacing.xSmall the scale is typographic, not layout:
            // this directory uses 2 inside a text stack and 4 between adjacent
            // labels, so no third in-between value can drift in.
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: AppSpacing.xSmall) {
                    Text(item.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    // Muted conversations wear a bell.slash so the "don't nudge
                    // me" state is legible in the directory, not just the thread.
                    if item.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                            .accessibilityHidden(true)
                    }

                    // The row keeps its glyph inside the collapsed section: the
                    // section header is scrolled away once a long list is open,
                    // and the title itself is already the masked placeholder,
                    // which on its own reads as a bug rather than as a choice
                    // the user made.
                    if item.isBlocked {
                        Image(systemName: "hand.raised.fill")
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                            .accessibilityHidden(true)
                    }
                }

                Label(item.subtitle, systemImage: item.balancePolarity.systemImage)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: AppSpacing.small)

            trailingCluster
        }
        .padding(AppSpacing.large)
        .frame(minHeight: 92)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("chat_open_hint".localized)
    }

    // Trailing column: relative last-activity date and unsettled dot on top,
    // the amount — the core datum — in semibold primary beneath, with the
    // direction word under it. Weight and position carry meaning; the
    // palette stays monochrome.
    @ViewBuilder
    private var trailingCluster: some View {
        if item.timestampText != nil || item.amountText != nil || item.isUnsettled {
            VStack(alignment: .trailing, spacing: 4) {
                if item.timestampText != nil || item.isUnsettled {
                    HStack(spacing: 4) {
                        if let timestampText = item.timestampText {
                            Text(timestampText)
                                .font(.footnote)
                                .monospacedDigit()
                                .foregroundStyle(AppColors.textSecondary)
                                .lineLimit(1)
                        }

                        if item.isUnsettled {
                            Circle()
                                .fill(AppColors.textPrimary)
                                .frame(width: 8, height: 8)
                        }
                    }
                }

                if let amountText = item.amountText {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(amountText)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                            // A large balance in a debt app shrinks to fit the
                            // trailing column before it wraps to a second line,
                            // matching the money scaling used on the hero amounts.
                            .minimumScaleFactor(0.72)
                            // Balance rolls in place when a realtime event lands,
                            // instead of hard-swapping; monospaced + Reduce-Motion
                            // gated via the shared money primitive.
                            .numericMoney(amountText)

                        if let directionText = item.directionText {
                            Text(directionText)
                                .font(.footnote)
                                .foregroundStyle(AppColors.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var accessibilityDescription: String {
        var parts = [item.title, item.typeLabel, item.subtitle]
        if let directionText = item.directionText, let amountText = item.amountText {
            // The trailing cluster is accessibilityHidden, so this is the row's
            // only spoken figure — group it the way VoiceOver reads as one number.
            parts.append(
                "\(directionText) \(MoneyCodec.voiceOverAmountString(fromDisplayString: amountText))"
            )
        }
        if let timestampText = item.timestampText {
            parts.append(timestampText)
        }
        if item.isUnsettled {
            parts.append("chats_unsettled_indicator".localized)
        }
        if item.isMuted {
            parts.append("pair_menu_mute".localized)
        }
        if item.isBlocked {
            parts.append("chats_blocked_row_indicator".localized)
        }
        return parts.joined(separator: ", ")
    }
}

private struct ChatsEmptyRow: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let secondaryButtonTitle: String
    let action: () -> Void
    let secondaryAction: () -> Void
    var notebookButtonTitle: String? = nil
    var notebookAction: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            AppEmptyState(
                systemImage: "bubble.left.and.bubble.right.fill",
                title: title,
                subtitle: subtitle
            )

            // The copy offers two routes, so the card does too: the toolbar "+"
            // menu was previously the only way to reach group creation.
            //
            // A phone-only session gets a third, and it leads: both chat routes
            // raise the MyID sheet, so on a card that offered only those two the
            // whole screen resolved to a passport demand. The notebook needs
            // neither MyID nor anyone else, which is why it takes the primary
            // slot when it is offered at all.
            VStack(spacing: AppSpacing.small) {
                if let notebookButtonTitle, let notebookAction {
                    Button(notebookButtonTitle, action: notebookAction)
                        .font(.headline)
                        .buttonStyle(.appPrimary())

                    Button(buttonTitle, action: action)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(maxWidth: .infinity)
                        .appMinimumHitTarget()
                } else {
                    Button(buttonTitle, action: action)
                        .font(.headline)
                        .buttonStyle(.appPrimary())
                }

                Button(secondaryButtonTitle, action: secondaryAction)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .appMinimumHitTarget()
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.large)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A redacted skeleton shaped like the conversation rows it precedes — avatar
/// disc plus two text lines, three times — so data settles into place without
/// the layout jump a centered spinner causes.
private struct ChatsLoadingSkeleton: View {
    private let rowCount = 3

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rowCount, id: \.self) { index in
                ChatsLoadingSkeletonRow()

                if index < rowCount - 1 {
                    AppRowSeparator(
                        leadingInset: AppRowSeparator.textColumnInset(
                            rowPadding: AppSpacing.large,
                            glyphSize: ChatsConversationRow.avatarBaseSize,
                            gap: AppSpacing.medium
                        )
                    )
                }
            }
        }
        .redacted(reason: .placeholder)
    }
}

private struct ChatsLoadingSkeletonRow: View {
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = ChatsConversationRow.avatarBaseSize

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Circle()
                .fill(AppColors.surfaceInset)
                .frame(width: avatarSize, height: avatarSize)

            // Shapes, not stand-in copy. The two lines used to be hardcoded
            // English sentences leaning on .redacted to hide them; a bar cannot
            // leak a language, and it matches how every other skeleton in the
            // app (ActivityLoadingSkeleton and friends) is built.
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.surfaceInset)
                    .frame(maxWidth: 200)
                    .frame(height: 18)

                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.surfaceInset)
                    .frame(maxWidth: 140)
                    .frame(height: 15)
            }

            Spacer(minLength: AppSpacing.small)
        }
        .padding(AppSpacing.large)
        .frame(minHeight: 92)
    }
}
