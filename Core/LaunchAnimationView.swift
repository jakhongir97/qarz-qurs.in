import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

// MARK: - LaunchAnimationView (≈ 2.0s total)

struct LaunchAnimationView: View {
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    private let logoSize: CGFloat = 111 // matches your storyboard constraints

    @State private var didStart = false
    
    @State private var iconZoom: CGFloat = 1.0

    // Overlay
    @State private var overlayOpacity: Double = 1

    // Ring
    @State private var ringOpacity: Double = 0
    @State private var ringScale: CGFloat = 0.92
    @State private var ringRotation: Double = 0

    // Dot + notch
    @State private var notchReveal: CGFloat = 0          // 0..1
    @State private var dotScale: CGFloat = 0.001         // 0..1
    @State private var dotDistanceFactor: CGFloat = 0.86 // starts closer, moves to 1
    @State private var dotNudge: CGFloat = 0             // tiny move to “separate”

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            LaunchMorphIcon(
                size: logoSize,
                ringOpacity: ringOpacity,
                ringScale: ringScale,
                ringRotation: ringRotation,
                notchReveal: notchReveal,
                dotScale: dotScale,
                dotDistanceFactor: dotDistanceFactor,
                dotNudge: dotNudge,
                displayScale: displayScale
            )
            .foregroundStyle(.white)
            .scaleEffect(iconZoom)
        }
        .opacity(overlayOpacity)
        .allowsHitTesting(overlayOpacity > 0.01)
        .onAppear { startIfNeeded() }
    }

    @MainActor
    private func startIfNeeded() {
        guard !didStart else { return }
        didStart = true

        // Reset to a clean first frame
        overlayOpacity = 1
        ringOpacity = 0
        ringScale = 0.92
        ringRotation = 0
        notchReveal = 0
        dotScale = 0.001
        dotDistanceFactor = 0.86
        dotNudge = 0
        iconZoom = 1.0

        Task { @MainActor in
            if reduceMotion {
                ringOpacity = 1
                ringScale = 1
                ringRotation = 0
                notchReveal = 1
                dotScale = 1
                dotDistanceFactor = 1
                dotNudge = 0

                let zoom: Double = 0.16
                withAnimation(.easeInOut(duration: zoom)) { iconZoom = 1.03 } // smaller than 1.08
                try? await Task.sleep(nanoseconds: UInt64(zoom * 1_000_000_000))

                let fade: Double = 0.22
                withAnimation(.easeOut(duration: fade)) { overlayOpacity = 0 }
                try? await Task.sleep(nanoseconds: UInt64(fade * 1_000_000_000))

                onFinished()
                return
            }

            // --- 2.00s master timeline ---
            let initialDelay: UInt64 = 60_000_000     // 0.06s
            let toSeparation: UInt64 = 440_000_000    // 0.44s
            let settleDelay: UInt64  = 160_000_000    // 0.16s
            let holdDelay: UInt64    = 880_000_000    // 0.88s
            let fadeDuration: Double = 0.26           // 0.26s
            let afterFade: UInt64    = 200_000_000    // 0.20s

            try? await Task.sleep(nanoseconds: initialDelay)

            // 1) Full ring appears (no notch, no dot)
            withAnimation(.spring(response: 0.40, dampingFraction: 0.86)) {
                ringOpacity = 1
                ringScale = 1
            }
            haptic(.soft)

            // 2) Ring “circles” (spin) while still full
            withAnimation(.easeInOut(duration: 1.25)) {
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

            // 4.5) Photo zoom-in (camera push)
            let zoomDuration: Double = 0.22
            withAnimation(.easeInOut(duration: zoomDuration)) {
                iconZoom = 1.28
            }

            // optionally let zoom start to read before fading
            try? await Task.sleep(nanoseconds: 80_000_000)

            // 5) Fade out overlay
            withAnimation(.easeOut(duration: fadeDuration)) {
                overlayOpacity = 0
            }

            try? await Task.sleep(nanoseconds: UInt64(fadeDuration * 1_000_000_000))
            try? await Task.sleep(nanoseconds: afterFade)

            onFinished()
        }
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
