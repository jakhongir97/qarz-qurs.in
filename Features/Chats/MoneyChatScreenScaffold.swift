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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var distanceFromBottom: CGFloat = 0
    @State private var lastItemCount = 0

    /// Reduce Motion still lands on the latest message — it just gets there
    /// without the travelling scroll.
    private var scrollAnimation: Animation? {
        reduceMotion ? nil : AppMotion.standard
    }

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
                MoneyChatLoadingSkeleton()
            } else {
                GeometryReader { viewport in
                    ScrollViewReader { scrollProxy in
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: AppSpacing.large) {
                                contextCard
                                    .appScreenGutter()
                                    .padding(.top, 2)

                                content
                                    .appScreenGutter()
                                    .padding(.bottom, AppSpacing.screenGutter)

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
                                animation: scrollAnimation
                            )
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if !isNearBottom && itemCount > 0 {
                                jumpToLatestButton {
                                    MoneyChatPresentationSupport.scrollToBottom(
                                        anchorId: bottomAnchorId,
                                        using: scrollProxy,
                                        animation: scrollAnimation
                                    )
                                }
                            }
                        }
                        // The scroll-to-latest affordance springs in the way
                        // system scroll chrome does; Reduce Motion just fades it.
                        .animation(
                            reduceMotion ? nil : AppMotion.spring,
                            value: isNearBottom
                        )
                    }
                }
            }
        }
        // The system inline title restores automatic truncation/centering, the
        // push/pop title cross-fade and the VoiceOver "heading" rotor semantics
        // a hand-rolled .principal Text throws away.
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        Button(action: action) {
            Image(systemName: "chevron.down")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                // A floating overlay control is the canonical Liquid Glass placement:
                // glass on iOS 26, the app's surface disc with a hairline below it.
                .appGlass(in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, AppSpacing.screenGutter)
        .padding(.bottom, AppSpacing.large)
        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
        .accessibilityLabel("chat_jump_to_latest".localized)
    }
}

/// Loading placeholder shaped like the thread it precedes — the dominant
/// context card plus alternating bubble placeholders above the composer — so
/// the screen never reads as an empty void with a lone spinner and content
/// arrival causes no full-page layout shift.
private struct MoneyChatLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    /// Incoming, outgoing, incoming: the same rhythm a loaded thread has.
    private let placeholders: [(isOutgoing: Bool, height: CGFloat)] = [
        (false, 124),
        (true, 96),
        (false, 124)
    ]

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.large) {
            RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                .fill(AppColors.primary.opacity(0.88))
                .frame(height: 180)

            VStack(spacing: AppSpacing.medium) {
                ForEach(Array(placeholders.enumerated()), id: \.offset) { _, placeholder in
                    HStack(spacing: 0) {
                        if placeholder.isOutgoing {
                            Spacer(minLength: AppSpacing.xxLarge)
                        }

                        RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                            .fill(palette.surfaceAlt)
                            .frame(height: placeholder.height)
                            .frame(maxWidth: 300)

                        if !placeholder.isOutgoing {
                            Spacer(minLength: AppSpacing.xxLarge)
                        }
                    }
                }
            }
        }
        .appScreenGutter()
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .redacted(reason: .placeholder)
        .opacity(isDimmed ? 0.6 : 1)
        // Reduce Motion gets a still skeleton: an endlessly breathing placeholder
        // is exactly the kind of looping animation the setting exists to stop.
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}
