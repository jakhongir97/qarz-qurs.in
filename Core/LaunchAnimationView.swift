import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

// MARK: - LaunchAnimationView (≈ 2.0s total)

struct LaunchAnimationView: View {
    @Binding var heroTargetFrame: CGRect?
    var heroEnabled: Bool = true
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    private let logoSize: CGFloat = 111 // matches your storyboard constraints

    @State private var didStart = false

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
        .allowsHitTesting(backgroundOpacity > 0.01 || morphOpacity > 0.01 || heroOpacity > 0.01)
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

                onFinished()
                return
            }

            // --- 2.00s master timeline ---
            let initialDelay: UInt64 = 60_000_000     // 0.06s
            let toSeparation: UInt64 = 440_000_000    // 0.44s
            let settleDelay: UInt64  = 160_000_000    // 0.16s
            let holdDelay: UInt64    = 820_000_000    // 0.82s
            let fadeDuration: Double = 0.20           // 0.20s
            let afterFade: UInt64    = 120_000_000    // 0.12s

            try? await Task.sleep(nanoseconds: initialDelay)

            // 1) Full ring appears (no notch, no dot)
            withAnimation(.spring(response: 0.40, dampingFraction: 0.86)) {
                ringOpacity = 1
                ringScale = 1
            }
            haptic(.soft)

            // 2) Ring “circles” (spin) while still full
            withAnimation(.easeInOut(duration: 1.15)) {
                ringRotation = 540 // 1.5 turns reads better than 360
            }

            // 3) Separate the point + reveal notch during the spin
            try? await Task.sleep(nanoseconds: toSeparation)
            haptic(.light)
            withAnimation(.spring(response: 0.46, dampingFraction: 0.70)) {
                dotScale = 1
                dotDistanceFactor = 1
                notchReveal = 1
                dotNudge = 2.2
            }

            // settle the nudge
            try? await Task.sleep(nanoseconds: settleDelay)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                dotNudge = 0
            }

            // 4) Hold final exact logo
            try? await Task.sleep(nanoseconds: holdDelay)
            haptic(.rigid)

            // 4.5) Subtle camera push
            let zoomDuration: Double = 0.16
            withAnimation(.easeOut(duration: zoomDuration)) {
                iconZoom = 1.06
            }

            // let the zoom read briefly
            try? await Task.sleep(nanoseconds: 70_000_000)

            let targetFrame = await resolveHeroTargetFrame()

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
                withAnimation(.spring(response: 0.38, dampingFraction: 0.92)) {
                    heroScale = targetScale
                    heroPosition = snappedCenter
                }

                try? await Task.sleep(nanoseconds: 280_000_000)

                withAnimation(.easeOut(duration: 0.10)) {
                    heroOpacity = 0
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            } else {
                // 5) Fade out overlay
                withAnimation(.easeOut(duration: fadeDuration)) {
                    backgroundOpacity = 0
                    morphOpacity = 0
                }

                try? await Task.sleep(nanoseconds: UInt64(fadeDuration * 1_000_000_000))
                try? await Task.sleep(nanoseconds: afterFade)
            }

            onFinished()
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

        for _ in 0..<8 {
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

            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        return heroTargetFrame
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        #if canImport(UIKit)
        let g = UIImpactFeedbackGenerator(style: style)
        g.prepare()
        g.impactOccurred()
        #endif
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
