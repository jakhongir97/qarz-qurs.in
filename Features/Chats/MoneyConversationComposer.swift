import SwiftUI

struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
            }

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.footnote.weight(.medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 28)
        .chatCardStyle(cornerRadius: 24)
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
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.background)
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
                        .stroke(AppColors.border, lineWidth: 0.75)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
    }
}
