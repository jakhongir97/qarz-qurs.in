import SwiftUI

/// The thread's empty card. It is now just `AppEmptyState` on a chat surface,
/// so the glyph, type ramp and CTA treatment match every other empty state in
/// the app instead of being a fourth hand-rolled variant.
struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        AppEmptyState(
            systemImage: "bubble.left.and.bubble.right.fill",
            title: title,
            subtitle: subtitle,
            actionTitle: actionTitle,
            action: action
        )
        .chatCardStyle(cornerRadius: AppRadius.large)
    }
}

struct MoneyChatTransactionAction: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let action: () -> Void

    init(id: String? = nil, title: String, systemImage: String, action: @escaping () -> Void) {
        self.id = id ?? title.lowercased()
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}

/// Communicates whether the surrounding money thread has zero timeline items,
/// so the bottom action bar can make CTA emphasis state-aware: in an empty
/// thread "Add" is the only action that can move the user forward, so it takes
/// the filled inverse pill while "Pay" is demoted to the quiet outline style.
private struct MoneyChatThreadIsEmptyKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var moneyChatThreadIsEmpty: Bool {
        get { self[MoneyChatThreadIsEmptyKey.self] }
        set { self[MoneyChatThreadIsEmptyKey.self] = newValue }
    }
}

struct MoneyChatTransactionActions: View {
    let actions: [MoneyChatTransactionAction]
    @Environment(\.moneyChatThreadIsEmpty) private var threadIsEmpty
    @Environment(\.colorScheme) private var colorScheme

    private var payAction: MoneyChatTransactionAction? {
        actions.first { $0.id == "pay" }
    }

    private var addActions: [MoneyChatTransactionAction] {
        actions.filter { $0.id != "pay" }
    }

    @ViewBuilder
    var body: some View {
        if !actions.isEmpty {
            HStack(spacing: AppSpacing.medium) {
                if !addActions.isEmpty {
                    Menu {
                        ForEach(addActions) { item in
                            Button(action: item.action) {
                                Label(item.title, systemImage: item.systemImage)
                            }
                        }
                    } label: {
                        actionPill(
                            title: "chat_add".localized,
                            systemImage: "plus",
                            isProminent: threadIsEmpty
                        )
                    }
                    .buttonStyle(.plain)
                }

                if let payAction {
                    Button(action: payAction.action) {
                        actionPill(
                            title: payAction.title,
                            systemImage: "arrow.up.right",
                            isProminent: !threadIsEmpty
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, AppSpacing.small)
            .appScreenGutter()
            .padding(.vertical, AppSpacing.small)
            // The bar and the thread share one background colour, so without a
            // defined edge the cards under it looked clipped by nothing. A
            // hairline gives the occlusion a boundary to happen at.
            .background(AppColors.background)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(AppColors.border)
                    .frame(height: AppHairline.width(for: colorScheme))
            }
        }
    }

    @ViewBuilder
    private func actionPill(
        title: String,
        systemImage: String,
        isProminent: Bool
    ) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline.weight(.semibold))
            .foregroundStyle(isProminent ? AppColors.onPrimary : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(isProminent ? AppColors.primary : AppColors.surface)
            .overlay {
                if !isProminent {
                    RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
                        .stroke(AppColors.border, lineWidth: AppHairline.width(for: colorScheme))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
    }
}
