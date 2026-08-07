import SwiftUI

/// Everyone the viewer has blocked, and the one control that reverses it.
///
/// Handoff §13.8 makes this screen mandatory, not optional: "Unblock must exist
/// in the UI. Put a 'Blocked users' row in Profile backed by `GET /me/blocks`."
/// A block that cannot be undone from the product is a worse review finding than
/// no block at all, because it is a control that permanently changes what a user
/// can see with no way back.
///
/// It reads `ModerationStore` rather than fetching for itself — unlike
/// `ProfileLegalDocumentsView`, whose shape this otherwise copies. The list and
/// the blocked-id set that drives masking everywhere else must not be two
/// separate truths: unblocking here has to un-hide text in the pair timeline on
/// the same frame, and that only holds if one object owns both.
struct BlockedUsersView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var moderation = ModerationStore.shared
    @Environment(\.colorScheme) private var colorScheme

    /// The row currently in flight. Per-row rather than screen-wide so unblocking
    /// one person does not freeze the rest of the list — the `FindPeopleView`
    /// idiom, which has the same "several independent row commands" shape.
    @State private var unblockingUserId: Int?
    /// Failures from the command, kept apart from `blocksErrorMessage` (which is
    /// the *fetch*'s failure). Collapsing the two let a failed unblock erase the
    /// reason the list was empty in the first place.
    @State private var actionErrorMessage: String?

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        List {
            // No MyID gate here anymore. The 1.2 safety controls were deliberately
            // ungated server-side (wepay `94a45d0`: `/me/blocks*` sits on plain
            // `auth:sanctum`, "the LEAST gated authenticated routes in the API"),
            // so any live session may read and edit its own blocked list — and
            // must be able to: a phone-only user can be harassed through pushes
            // before they can verify. Only a restricted account keeps a wall,
            // because for it every command fails anyway.
            if appState.identityAccessState == .accountRestricted {
                restrictedGate
            } else {
                if let actionErrorMessage, !actionErrorMessage.isEmpty {
                    AppErrorBanner(message: actionErrorMessage)
                        .padding(.vertical, 4)
                }

                if moderation.isLoadingBlocks && moderation.blocks.isEmpty {
                    ContactsLoadingRow(title: "blocked_users_loading".localized)
                } else if let errorMessage = moderation.blocksErrorMessage, !errorMessage.isEmpty {
                    AppErrorBanner(
                        message: errorMessage,
                        onRetry: { Task { await moderation.refreshBlocks() } }
                    )
                    .padding(.vertical, 4)
                } else if moderation.blocks.isEmpty {
                    // Not an error and not an instruction to go block someone —
                    // it says where the control lives, because the only way to
                    // arrive here with an empty list is to have gone looking for
                    // it.
                    AppEmptyState(
                        systemImage: "hand.raised",
                        title: "blocked_users_empty_title".localized,
                        subtitle: "blocked_users_empty_subtitle".localized
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(moderation.blocks) { block in
                        BlockedUserRow(
                            block: block,
                            isUnblocking: unblockingUserId == block.userId,
                            onUnblock: { performUnblock(block.userId) }
                        )
                        .listRowInsets(EdgeInsets(
                            top: AppSpacing.small,
                            leading: 0,
                            bottom: AppSpacing.small,
                            trailing: 0
                        ))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("blocked_users_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadIfPossible()
        }
        .refreshable {
            await loadIfPossible()
        }
    }

    /// The one wall left. No Verify action, deliberately: MyID completes for a
    /// suspended account and is even handed an identity-verified token
    /// (`CompleteMyIdVerificationAction.php:316-322`), but the gate reads
    /// `status`, so offering it here is the loop itself —
    /// `AppState.requestIdentityVerification` refuses on this state anyway.
    private var restrictedGate: some View {
        AppEmptyState(
            systemImage: "person.crop.circle.badge.exclamationmark",
            title: "account_suspended_title".localized,
            subtitle: "account_suspended_body".localized
        )
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
    }

    private func loadIfPossible() async {
        // `refreshBlocks` self-guards on a live session; a failure renders the
        // banner with the server's own words, which covers every remaining
        // "cannot" (including a restricted account racing the `/me` answer).
        await moderation.refreshBlocks()
    }

    /// `@MainActor` so the `Task` inherits the main actor and the two `@State`
    /// writes after the `await` do not land off it.
    @MainActor
    private func performUnblock(_ userId: Int) {
        guard unblockingUserId == nil else { return }
        unblockingUserId = userId
        actionErrorMessage = nil

        Task {
            let outcome = await moderation.unblock(userId: userId)
            unblockingUserId = nil

            switch outcome {
            case .unblocked:
                // Restoring somebody is the forward direction of this screen, so
                // it takes the success notification; the warning buzz belongs to
                // the block itself.
                AppHaptics.success()
            case .blocked:
                break
            case .failed(let message):
                AppHaptics.error()
                actionErrorMessage = message
            }
        }
    }
}

/// One blocked person: who they are, when it happened, and Unblock.
///
/// The name is the one blocked-user string in the app that is deliberately NOT
/// masked (`Models/Moderation.swift:191-194`) — an unblock list of anonymous rows
/// cannot be used for the one thing it exists for. `resolvedDisplayName` falls
/// back to the id, so a row is never blank even when
/// `ListUserBlocksController.php:26` trims `full_name` to an empty string.
private struct BlockedUserRow: View {
    let block: UserBlock
    let isUnblocking: Bool
    let onUnblock: () -> Void

    /// When it happened, and why — when the client recorded a why. `reason` is a
    /// free 64-character tag server-side, so a value that happens to be one of
    /// the report reasons is translated and anything else is shown verbatim
    /// rather than swallowed.
    private var detailText: String? {
        var parts: [String] = []

        if let when = MoneyChatFormatSupport.timeLabel(
            block.blockedAt,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday",
            includesTimeOfDay: false
        ) {
            parts.append(String(format: "blocked_users_blocked_at".localized, when))
        }

        if let reason = block.reason?.trimmingCharacters(in: .whitespacesAndNewlines),
           !reason.isEmpty {
            parts.append(ReportReason(rawValue: reason)?.localizedLabel ?? reason)
        }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: block.resolvedDisplayName, size: AppIconSize.medium)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(block.resolvedDisplayName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let detailText {
                    Text(detailText)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(2)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: AppSpacing.small)

            if isUnblocking {
                ProgressView()
            } else {
                // `.borderless` and not `.plain`: inside a `List` row a `.plain`
                // button takes the whole row as its hit area, and a row-wide tap
                // that silently un-hides someone's messages is exactly the
                // accident this screen must not have.
                Button(action: onUnblock) {
                    Text("unblock_user_action".localized)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(AppColors.primary)
                        .appControlLabelGeometry(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("blocked_users_unblock_\(block.userId)")
            }
        }
        .padding(AppSpacing.large)
        .appSurface(shadow: .none)
    }
}
