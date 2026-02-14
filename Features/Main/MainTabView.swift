
import SwiftUI

struct MainTabView: View {
    @State private var showChats = false
    @State private var showAI = false
    @State private var hideBottomButtons = false
    @State private var isHomeVisible = false
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        NavigationStack {
            HomeView(
                hideBottomButtons: $hideBottomButtons,
                onHomeVisibilityChanged: { isVisible in
                    isHomeVisible = isVisible
                }
            )
                .navigationDestination(isPresented: $showChats) {
                    ChatsView(hideBottomButtons: $hideBottomButtons)
                }
        }
        .overlay(alignment: .bottom) {
            if isHomeVisible && !hideBottomButtons && !showChats && !showAI {
                HStack {
                    // Bottom Left: Chat
                    GlassButton {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.white)
                    } action: {
                        showChats = true
                    }
                    
                    Spacer()
                    
                    // Bottom Right: AI Assistant
                    AssistantOrbButton {
                        showAI = true
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: hideBottomButtons)
        .sheet(isPresented: $showAI) {
            VIAssistantView(isPresented: $showAI)
                .presentationDetents([.height(165), .medium])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .presentationBackground(.thinMaterial)
        }
    }
}

// MARK: - Components

struct GlassButton<Content: View>: View {
    let content: Content
    let action: () -> Void
    
    init(@ViewBuilder content: () -> Content, action: @escaping () -> Void) {
        self.content = content()
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.9)
                
                // Glass shine effect
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.5), .white.opacity(0.1), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                
                content
            }
            .frame(width: 50, height: 50)
            .shadow(color: Color.black.opacity(0.15), radius: 10, x: 0, y: 5)
        }
    }
}

struct AssistantOrbButton: View {
    let action: () -> Void
    @State private var glowPulse = false
    
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.cyan.opacity(0.45),
                                        Color.blue.opacity(0.4),
                                        Color.pink.opacity(0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                
                Circle()
                    .strokeBorder(
                        AngularGradient(
                            colors: [.cyan, .blue, .indigo, .pink, .cyan],
                            center: .center
                        ),
                        lineWidth: 2
                    )
                
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)
            .shadow(color: Color.cyan.opacity(glowPulse ? 0.6 : 0.28), radius: glowPulse ? 18 : 10, x: 0, y: 0)
            .shadow(color: Color.blue.opacity(glowPulse ? 0.42 : 0.2), radius: glowPulse ? 24 : 12, x: 0, y: 6)
            .scaleEffect(glowPulse ? 1.03 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("tab_ai_assistant".localized)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                glowPulse = true
            }
        }
    }
}

struct VIAssistantView: View {
    @Binding var isPresented: Bool
    @State private var text: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.cyan.opacity(0.8), .blue.opacity(0.8), .indigo.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 34, height: 34)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("tab_ai_assistant".localized)
                        .font(.body)
                    Text("ai_ask_hint".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
                
                TextField("Type or ask...", text: $text)
                    .textInputAutocapitalization(.sentences)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.12))
            )
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            LinearGradient(
                colors: [Color.cyan.opacity(0.1), Color.blue.opacity(0.1), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
