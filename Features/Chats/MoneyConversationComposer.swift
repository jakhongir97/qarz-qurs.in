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

struct MoneyChatTransactionActions: View {
    let actions: [MoneyChatTransactionAction]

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
                        Label("chat_add".localized, systemImage: "plus")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(AppColors.surface)
                            .overlay {
                                RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
                                    .stroke(AppColors.border, lineWidth: 0.75)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if let payAction {
                    Button(action: payAction.action) {
                        Label(payAction.title, systemImage: "arrow.up.right")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColors.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(AppColors.primary)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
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
}
