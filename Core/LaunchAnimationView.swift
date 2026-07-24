import SwiftUI

// MARK: - LaunchAnimationView (≈ 0.9s total, tap anywhere to skip)

struct LaunchAnimationView: View {
    @Binding var heroTargetFrame: CGRect?
    var heroEnabled: Bool = true
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    private let logoSize: CGFloat = 111 // matches your storyboard constraints

    @State private var didStart = false
    @State private var didFinish = false

    @State private var iconZoom: CGFloat = 1.0

    // Overlay
    @State private var backgroundOpacity: Double = 1
    @State private var morphOpacity: Double = 1
    @State private var heroOpacity: Double = 0

    // Hero
    @State private var heroScale: CGFloat = 1.0
    @State private var heroPosition: CGPoint = .zero
    @State private var containerFrame: CGRect = .zero

    // Ring
    @State private var ringOpacity: Double = 0
    @State private var ringScale: CGFloat = 0.92
    @State private var ringRotation: Double = 0

    // Dot + notch
    @State private var notchReveal: CGFloat = 0          // 0..1
    @State private var dotScale: CGFloat = 0.001         // 0..1
    @State private var dotDistanceFactor: CGFloat = 0.86 // starts closer, moves to 1
    @State private var dotNudge: CGFloat = 0             // tiny move to “separate”

    private var resolvedDisplayScale: CGFloat {
        guard displayScale.isFinite, displayScale > 0 else { return 1 }
        return displayScale
    }

    var body: some View {
        GeometryReader { proxy in
            let globalFrame = proxy.frame(in: .global)
            let center = CGPoint(x: proxy.size.width * 0.5, y: proxy.size.height * 0.5)

            ZStack {
                AppColors.background
                    .opacity(backgroundOpacity)
                    .ignoresSafeArea()

                LaunchMorphIcon(
                    size: logoSize,
                    ringOpacity: ringOpacity,
                    ringScale: ringScale,
                    ringRotation: ringRotation,
                    notchReveal: notchReveal,
                    dotScale: dotScale,
                    dotDistanceFactor: dotDistanceFactor,
                    dotNudge: dotNudge,
                    displayScale: resolvedDisplayScale
                )
                .foregroundStyle(AppColors.primary)
                .scaleEffect(iconZoom)
                .opacity(morphOpacity)

                QarzQursLogo(size: logoSize, variant: .icon, animateWordmark: false)
                    .foregroundStyle(AppColors.primary)
                    .scaleEffect(heroScale)
                    .opacity(heroOpacity)
                    .position(heroPosition == .zero ? center : heroPosition)
            }
            .onAppear {
                containerFrame = globalFrame
                if heroPosition == .zero {
                    heroPosition = center
                }
                startIfNeeded(containerCenter: center)
            }
            .onChange(of: globalFrame) { newFrame in
                containerFrame = newFrame
            }
            .onChange(of: proxy.size) { newSize in
                let newCenter = CGPoint(x: newSize.width * 0.5, y: newSize.height * 0.5)
                if heroPosition == .zero {
                    heroPosition = newCenter
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("launch_skip".localized)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { finish() }
        .allowsHitTesting(backgroundOpacity > 0.01 || morphOpacity > 0.01 || heroOpacity > 0.01)
    }

    /// The single exit point, and idempotent: a tap can end the overlay ahead of the
    /// timeline, and whichever gets here first hands control to the app.
    @MainActor
    private func finish() {
        guard !didFinish else { return }
        didFinish = true

        backgroundOpacity = 0
        morphOpacity = 0
        heroOpacity = 0

        onFinished()
    }

    /// Sleeps, then reports whether the timeline should keep running. Once the user has
    /// skipped, the remaining steps must not animate anything back onto the screen.
    @MainActor
    private func waitUnlessSkipped(_ nanoseconds: UInt64) async -> Bool {
        try? await Task.sleep(nanoseconds: nanoseconds)
        return !didFinish
    }

    @MainActor
    private func startIfNeeded(containerCenter: CGPoint) {
        guard !didStart else { return }
        didStart = true

        // Reset to a clean first frame
        backgroundOpacity = 1
        morphOpacity = 1
        heroOpacity = 0
        ringOpacity = 0
        ringScale = 0.92
        ringRotation = 0
        notchReveal = 0
        dotScale = 0.001
        dotDistanceFactor = 0.86
        dotNudge = 0
        iconZoom = 1.0
        heroScale = 1.0
        heroPosition = containerCenter

        Task { @MainActor in
            if reduceMotion {
                ringOpacity = 1
                ringScale = 1
                ringRotation = 0
                notchReveal = 1
                dotScale = 1
                dotDistanceFactor = 1
                dotNudge = 0

                let fade: Double = 0.16
                withAnimation(.easeOut(duration: fade)) {
                    backgroundOpacity = 0
                    morphOpacity = 0
                }
                try? await Task.sleep(nanoseconds: UInt64(fade * 1_000_000_000))

                finish()
                return
            }

            // --- 0.90s master timeline ---
            // Kept short on purpose: this is a utility people open to check a balance,
            // so the brand beat has to be over before it registers as a wait.
            let initialDelay: UInt64 = 40_000_000     // 0.04s
            let toSeparation: UInt64 = 200_000_000    // 0.20s
            let settleDelay: UInt64  = 100_000_000    // 0.10s
            let holdDelay: UInt64    = 140_000_000    // 0.14s
            let fadeDuration: Double = 0.16           // 0.16s
            let afterFade: UInt64    = 60_000_000     // 0.06s

            guard await waitUnlessSkipped(initialDelay) else { return }

            // 1) Full ring appears (no notch, no dot)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                ringOpacity = 1
                ringScale = 1
            }

            // 2) Ring “circles” (spin) while still full
            withAnimation(.easeInOut(duration: 0.55)) {
                ringRotation = 360 // one turn is all the shortened timeline can carry
            }

            // 3) Separate the point + reveal notch during the spin
            guard await waitUnlessSkipped(toSeparation) else { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.70)) {
                dotScale = 1
                dotDistanceFactor = 1
                notchReveal = 1
                dotNudge = 2.2
            }

            // settle the nudge
            guard await waitUnlessSkipped(settleDelay) else { return }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                dotNudge = 0
            }

            // 4) Hold final exact logo
            guard await waitUnlessSkipped(holdDelay) else { return }

            // 4.5) Subtle camera push
            let zoomDuration: Double = 0.12
            withAnimation(.easeOut(duration: zoomDuration)) {
                iconZoom = 1.06
            }

            // let the zoom read briefly
            guard await waitUnlessSkipped(40_000_000) else { return }

            let targetFrame = await resolveHeroTargetFrame()
            guard !didFinish else { return }

            if heroEnabled, let targetFrame, targetFrame.width > 0, targetFrame.height > 0 {
                let targetSize = min(targetFrame.width, targetFrame.height)
                let targetScale = targetSize / max(1, logoSize)
                let targetCenterGlobal = CGPoint(x: targetFrame.midX, y: targetFrame.midY)
                let targetCenter = CGPoint(
                    x: targetCenterGlobal.x - containerFrame.minX,
                    y: targetCenterGlobal.y - containerFrame.minY
                )
                let snappedCenter = snap(point: targetCenter, scale: resolvedDisplayScale)

                // Crossfade morph -> hero logo for a clean flight
                heroScale = iconZoom
                heroPosition = containerCenter
                withAnimation(.easeOut(duration: 0.08)) {
                    morphOpacity = 0
                    heroOpacity = 1
                }

                withAnimation(.easeOut(duration: 0.16)) {
                    backgroundOpacity = 0
                    iconZoom = 1.0
                }

                // Fly to the toolbar position
                withAnimation(.spring(response: 0.30, dampingFraction: 0.92)) {
                    heroScale = targetScale
                    heroPosition = snappedCenter
                }

                guard await waitUnlessSkipped(200_000_000) else { return }

                withAnimation(.easeOut(duration: 0.10)) {
                    heroOpacity = 0
                }
                guard await waitUnlessSkipped(90_000_000) else { return }
            } else {
                // 5) Fade out overlay
                withAnimation(.easeOut(duration: fadeDuration)) {
                    backgroundOpacity = 0
                    morphOpacity = 0
                }

                guard await waitUnlessSkipped(UInt64(fadeDuration * 1_000_000_000)) else { return }
                guard await waitUnlessSkipped(afterFade) else { return }
            }

            finish()
        }
    }

    private func snap(point: CGPoint, scale: CGFloat) -> CGPoint {
        CGPoint(
            x: (point.x * scale).rounded() / scale,
            y: (point.y * scale).rounded() / scale
        )
    }

    @MainActor
    private func resolveHeroTargetFrame() async -> CGRect? {
        var lastFrame: CGRect? = nil

        // Capped at ~0.15s: the polling used to be able to add 0.4s to the launch.
        for _ in 0..<5 {
            if didFinish { return nil }

            if let frame = heroTargetFrame, frame.width > 1, frame.height > 1 {
                if let lastFrame {
                    let stableX = abs(frame.midX - lastFrame.midX) < 0.5
                    let stableY = abs(frame.midY - lastFrame.midY) < 0.5
                    if stableX && stableY {
                        return frame
                    }
                }
                lastFrame = frame
            }

            try? await Task.sleep(nanoseconds: 30_000_000)
        }

        return heroTargetFrame
    }
}

// MARK: - Morph Icon (full ring -> notch reveal + dot separation)

private struct LaunchMorphIcon: View {
    let size: CGFloat

    let ringOpacity: Double
    let ringScale: CGFloat
    let ringRotation: Double

    let notchReveal: CGFloat
    let dotScale: CGFloat
    let dotDistanceFactor: CGFloat
    let dotNudge: CGFloat

    let displayScale: CGFloat

    var body: some View {
        let s = size

        // SAME ratios as your QarzQursLogo.iconView
        let Ro = 0.34711 * s
        let Ri = 0.22279 * s
        let Rd = 0.07868 * s

        let gap = max(0.02705 * s, 2.0 / displayScale)
        let notchRFinal = Rd + gap
        let notchR = notchRFinal * notchReveal

        let theta = CGFloat(39.357 * .pi / 180.0)
        let DcFinal = 0.31145 * s
        let Dc = DcFinal * dotDistanceFactor

        // Dot + notch center (screen space)
        let dx = Dc * cos(theta) + dotNudge
        let dy = Dc * sin(theta)

        ZStack {
            // Ring (full at start, notch reveals later)
            ZStack {
                // Outer filled circle (rotates)
                Circle()
                    .fill(.foreground)
                    .frame(width: 2 * Ro, height: 2 * Ro)
                    .rotationEffect(.degrees(ringRotation))

                // Inner hole (cut out)
                Circle()
                    .fill(Color.black)
                    .frame(width: 2 * Ri, height: 2 * Ri)
                    .blendMode(.destinationOut)

                // Notch around dot (cut out, does NOT rotate)
                Circle()
                    .fill(Color.black)
                    .frame(width: 2 * notchR, height: 2 * notchR)
                    .offset(x: dx, y: dy)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
            .opacity(ringOpacity)
            .scaleEffect(ringScale)

            // Dot (appears + separates)
            Circle()
                .fill(.foreground)
                .frame(width: 2 * Rd, height: 2 * Rd)
                .scaleEffect(dotScale)
                .offset(x: dx, y: dy)
        }
        .frame(width: s, height: s)
    }
}
