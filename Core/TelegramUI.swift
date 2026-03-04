import SwiftUI

struct TelegramTopToolbar<Leading: View, Trailing: View>: View {
    let title: String
    let leading: Leading
    let trailing: Trailing
    @Environment(\.colorScheme) private var colorScheme

    init(
        title: String,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            leading
            Spacer(minLength: 8)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .tracking(-0.43)
                .lineLimit(1)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(
            AppColors.background
                .opacity(colorScheme == .dark ? 0.95 : 0.98)
        )
    }
}

struct TelegramToolbarCapsuleButton: View {
    let title: String?
    let systemImage: String?
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    init(
        title: String,
        systemImage: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    init(
        systemImage: String,
        action: @escaping () -> Void
    ) {
        self.title = nil
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let title, !title.isEmpty {
                    Text(title)
                        .font(.system(size: 17, weight: .medium))
                } else {
                    Image(systemName: systemImage ?? "circle")
                        .font(.system(size: 18, weight: .semibold))
                }
            }
            .foregroundStyle(primaryText)
            .frame(height: 36)
            .padding(.horizontal, title == nil ? 11 : 12)
            .background(capsuleBackground)
        }
        .buttonStyle(.plain)
    }

    private var primaryText: Color {
        colorScheme == .dark ? .white : .black
    }

    private var capsuleBackground: some View {
        Capsule()
            .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))
            .overlay(
                Capsule()
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.07), lineWidth: 1)
            )
    }
}

struct TelegramGroupedCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(AppColors.textSecondary.opacity(0.22), lineWidth: 0.8)
        )
    }
}

struct TelegramRowSeparator: View {
    var inset: CGFloat = 62

    var body: some View {
        Divider()
            .padding(.leading, inset)
    }
}

struct TelegramLeadingIcon: View {
    let systemName: String
    var tint: Color = .primary

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(AppColors.surfaceHighlight)
                .frame(width: 30, height: 30)
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(AppColors.textSecondary.opacity(0.18), lineWidth: 1)
                )

            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}
