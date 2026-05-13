import SwiftUI
import UIKit

struct MoneyChatScreenScaffold<Trailing: View, Context: View, Content: View, Composer: View>: View {
    let title: String
    let isInitialLoading: Bool
    let itemCount: Int
    let bottomAnchorId: String
    @Binding var isKeyboardVisible: Bool
    @Binding var keyboardScrollAnimation: Animation
    let onBack: () -> Void
    let trailing: Trailing
    let contextCard: Context
    let content: Content
    let composer: Composer

    @Environment(\.colorScheme) private var colorScheme

    init(
        title: String,
        isInitialLoading: Bool,
        itemCount: Int,
        bottomAnchorId: String,
        isKeyboardVisible: Binding<Bool>,
        keyboardScrollAnimation: Binding<Animation>,
        onBack: @escaping () -> Void,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder contextCard: () -> Context,
        @ViewBuilder content: () -> Content,
        @ViewBuilder composer: () -> Composer
    ) {
        self.title = title
        self.isInitialLoading = isInitialLoading
        self.itemCount = itemCount
        self.bottomAnchorId = bottomAnchorId
        self._isKeyboardVisible = isKeyboardVisible
        self._keyboardScrollAnimation = keyboardScrollAnimation
        self.onBack = onBack
        self.trailing = trailing()
        self.contextCard = contextCard()
        self.content = content()
        self.composer = composer()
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
                    .scrollDismissesKeyboard(.interactively)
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
                            animation: isKeyboardVisible ? keyboardScrollAnimation : .easeOut(duration: 0.2)
                        )
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
                        keyboardScrollAnimation = MoneyChatPresentationSupport.keyboardAnimation(from: notification)
                        let keyboardVisible = MoneyChatPresentationSupport.isKeyboardVisibleFromFrame(notification)
                        isKeyboardVisible = keyboardVisible
                        MoneyChatPresentationSupport.scrollToBottom(
                            anchorId: bottomAnchorId,
                            using: scrollProxy,
                            animation: keyboardVisible ? keyboardScrollAnimation : nil
                        )
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .appToolbarGlassIconStyle()
            }
            .buttonStyle(.plain)
            .padding(.leading, 20)
            .padding(.top, 6)
            .offset(y: -56)
        }
        .overlay(alignment: .topTrailing) {
            trailing
                .padding(.trailing, 20)
                .padding(.top, 6)
                .offset(y: -56)
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
        }
    }
}
