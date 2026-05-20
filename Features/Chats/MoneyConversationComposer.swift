import SwiftUI

struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 28)
        .chatCardStyle(cornerRadius: 24)
    }
}

struct MoneyChatComposerAction: Identifiable {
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

struct MoneyChatComposer: View {
    @Binding var text: String
    let menuActions: [MoneyChatComposerAction]
    let suggestion: String?
    let onSend: () -> Void
    let autoFocusTextField: Bool
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isTextFieldFocused: Bool

    init(
        text: Binding<String>,
        menuActions: [MoneyChatComposerAction],
        suggestion: String?,
        onSend: @escaping () -> Void,
        autoFocusTextField: Bool = false
    ) {
        self._text = text
        self.menuActions = menuActions
        self.suggestion = suggestion
        self.onSend = onSend
        self.autoFocusTextField = autoFocusTextField
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: AppSpacing.small) {
            if let suggestion, trimmed.isEmpty {
                HStack(spacing: AppSpacing.xSmall) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .bold))
                    Text(suggestion)
                        .lineLimit(1)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppSpacing.small)
                .padding(.vertical, 6)
            }

            HStack(spacing: AppSpacing.small) {
                if menuActions.count == 1, let action = menuActions.first {
                    Button(action: action.action) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .appToolbarIconStyle(size: AppIconSize.medium, fill: palette.surfaceAlt)
                    }
                    .accessibilityLabel(action.title)
                } else {
                    Menu {
                        ForEach(menuActions) { item in
                            Button(action: item.action) {
                                Label(item.title, systemImage: item.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .appToolbarIconStyle(size: AppIconSize.medium, fill: palette.surfaceAlt)
                    }
                    .accessibilityLabel("new_chat_accessibility".localized)
                }

                ZStack(alignment: .leading) {
                    if text.isEmpty {
                        Text("message".localized)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.secondary)
                    }

                    TextField("", text: $text)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.primary)
                        .focused($isTextFieldFocused)
                        .submitLabel(.send)
                        .onSubmit {
                            let current = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !current.isEmpty {
                                onSend()
                            }
                        }
                }

                Button(action: onSend) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppColors.background)
                        .appToolbarIconStyle(size: AppIconSize.medium, fill: AppColors.primary)
                }
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.5 : 1)
                .accessibilityLabel("send_message_accessibility".localized)
            }
            .padding(.horizontal, AppSpacing.small)
            .padding(.vertical, AppSpacing.small)
            .background(palette.composerFill)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                    .stroke(palette.composerStroke, lineWidth: 1)
            )
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.vertical, AppSpacing.small)
        .background(Color.clear)
        .onAppear {
            guard autoFocusTextField else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                isTextFieldFocused = true
            }
        }
    }
}
