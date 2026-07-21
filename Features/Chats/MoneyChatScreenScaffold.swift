import SwiftUI

struct MoneyChatScreenScaffold<Trailing: View, Context: View, Content: View, BottomBar: View>: View {
    let title: String
    let isInitialLoading: Bool
    let itemCount: Int
    let bottomAnchorId: String
    let onBack: () -> Void
    let trailing: Trailing
    let contextCard: Context
    let content: Content
    let bottomBar: BottomBar

    @Environment(\.colorScheme) private var colorScheme

    init(
        title: String,
        isInitialLoading: Bool,
        itemCount: Int,
        bottomAnchorId: String,
        onBack: @escaping () -> Void,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder contextCard: () -> Context,
        @ViewBuilder content: () -> Content,
        @ViewBuilder bottomBar: () -> BottomBar
    ) {
        self.title = title
        self.isInitialLoading = isInitialLoading
        self.itemCount = itemCount
        self.bottomAnchorId = bottomAnchorId
        self.onBack = onBack
        self.trailing = trailing()
        self.contextCard = contextCard()
        self.content = content()
        self.bottomBar = bottomBar()
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            if isInitialLoading {
                ProgressView()
                    .tint(.primary)
            } else {
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 18) {
                            contextCard
                                .padding(.horizontal, 20)
                                .padding(.top, 2)

                            content
                                .padding(.horizontal, 20)
                                .padding(.bottom, 20)

                            Color.clear
                                .frame(height: 1)
                                .id(bottomAnchorId)
                        }
                    }
                    .onAppear {
                        MoneyChatPresentationSupport.scrollToBottom(
                            anchorId: bottomAnchorId,
                            using: scrollProxy,
                            animated: false
                        )
                    }
                    .onChange(of: itemCount) { _ in
                        MoneyChatPresentationSupport.scrollToBottom(
                            anchorId: bottomAnchorId,
                            using: scrollProxy,
                            animation: .easeOut(duration: 0.2)
                        )
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                .accessibilityLabel("back".localized)
            }

            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                trailing
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
    }
}
