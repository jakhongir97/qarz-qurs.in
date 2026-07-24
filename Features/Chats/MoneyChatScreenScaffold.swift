import SwiftUI

private struct MoneyChatBottomDistancePreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct MoneyChatScreenScaffold<Trailing: View, Context: View, Content: View, BottomBar: View>: View {
    let title: String
    let isInitialLoading: Bool
    let itemCount: Int
    let bottomAnchorId: String
    /// Kept for call-site compatibility. Navigation back is handled by the
    /// system back button so the interactive edge-swipe pop gesture works.
    let onBack: () -> Void
    let trailing: Trailing
    let contextCard: Context
    let content: Content
    let bottomBar: BottomBar

    @Environment(\.colorScheme) private var colorScheme
    @State private var distanceFromBottom: CGFloat = 0
    @State private var lastItemCount = 0

    private static var scrollSpaceName: String { "moneyChatScrollSpace" }

    /// Auto-scroll and the jump-to-latest affordance key off whether the
    /// bottom anchor is within roughly one card of the viewport bottom.
    private var isNearBottom: Bool {
        distanceFromBottom < 160
    }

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
        ZStack {
            ChatBackground()

            if isInitialLoading {
                ProgressView()
                    .tint(.primary)
            } else {
                GeometryReader { viewport in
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
                                    .background(
                                        GeometryReader { anchor in
                                            Color.clear.preference(
                                                key: MoneyChatBottomDistancePreferenceKey.self,
                                                value: anchor.frame(in: .named(Self.scrollSpaceName)).minY
                                                    - viewport.size.height
                                            )
                                        }
                                    )
                            }
                        }
                        .coordinateSpace(name: Self.scrollSpaceName)
                        .onPreferenceChange(MoneyChatBottomDistancePreferenceKey.self) { distance in
                            distanceFromBottom = distance
                        }
                        .onAppear {
                            lastItemCount = itemCount
                            MoneyChatPresentationSupport.scrollToBottom(
                                anchorId: bottomAnchorId,
                                using: scrollProxy,
                                animated: false
                            )
                        }
                        .onChange(of: itemCount) { newCount in
                            let delta = newCount - lastItemCount
                            lastItemCount = newCount

                            // Only follow genuinely new latest items while the
                            // reader is already at the bottom. Pagination merges
                            // and refresh-driven array replacements must never
                            // hijack the reading position.
                            guard isNearBottom, delta > 0, delta <= 2 else { return }

                            MoneyChatPresentationSupport.scrollToBottom(
                                anchorId: bottomAnchorId,
                                using: scrollProxy,
                                animation: .easeOut(duration: 0.2)
                            )
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if !isNearBottom && itemCount > 0 {
                                jumpToLatestButton {
                                    MoneyChatPresentationSupport.scrollToBottom(
                                        anchorId: bottomAnchorId,
                                        using: scrollProxy,
                                        animation: .easeOut(duration: 0.2)
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                trailing
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
                .environment(\.moneyChatThreadIsEmpty, itemCount == 0)
        }
    }

    private func jumpToLatestButton(action: @escaping () -> Void) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return Button(action: action) {
            Image(systemName: "chevron.down")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(
                    Circle()
                        .fill(palette.surface)
                        .overlay(
                            Circle()
                                .stroke(palette.border, lineWidth: 1)
                        )
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, 20)
        .padding(.bottom, 16)
        .accessibilityLabel("chat_jump_to_latest".localized)
    }
}
