import SwiftUI

struct QarzQursLogo: View {
    enum Variant {
        case icon
        case lockup // renders: [icon]arz-[icon]urs
    }

    var size: CGFloat = 60
    var variant: Variant = .icon
    var animateWordmark: Bool = true

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase: Int {
        case iconOnly = 0
        case qarz = 1
        case full = 2
    }

    @State private var phase: Phase = .iconOnly
    @State private var didStart = false

    private var resolvedDisplayScale: CGFloat {
        guard displayScale.isFinite, displayScale > 0 else { return 1 }
        return displayScale
    }

    var body: some View {
        Group {
            switch variant {
            case .icon:
                iconView(s: size)

            case .lockup:
                lockupView
            }
        }
        .accessibilityHidden(true)
    }

    private var lockupView: some View {
        let fontSize = max(20, size * 0.68)          // ties text size to icon size
        let iconGap  = CGFloat.zero
        let dashGap  = max(6,  size * 0.10)

        return HStack(spacing: 0) {
            // First Q (icon)
            iconView(s: size)
                .padding(.trailing, iconGap)

            // "arz"
            Text("arz")
                .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                .opacity(phase.rawValue >= Phase.qarz.rawValue ? 1 : 0)
                .offset(y: phase.rawValue >= Phase.qarz.rawValue ? 0 : 6)
                .blur(radius: phase.rawValue >= Phase.qarz.rawValue ? 0 : 6)
                .animation(.spring(response: 0.45, dampingFraction: 0.92), value: phase)

            // "- Qurs" part
            Group {
                Text("-")
                    .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                    .padding(.horizontal, dashGap)

                iconView(s: size)
                    .padding(.trailing, iconGap)

                Text("urs")
                    .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            }
            .opacity(phase == .full ? 1 : 0)
            .offset(y: phase == .full ? 0 : 6)
            .blur(radius: phase == .full ? 0 : 6)
            .animation(.spring(response: 0.50, dampingFraction: 0.92), value: phase)
        }
        .onAppear { startWordmarkIfNeeded() }
        .onChange(of: variant) { _ in
            // If caller switches variant at runtime, restart cleanly.
            didStart = false
            phase = .iconOnly
            startWordmarkIfNeeded()
        }
    }

    private func startWordmarkIfNeeded() {
        guard variant == .lockup else { return }
        guard !didStart else { return }
        didStart = true

        if reduceMotion || !animateWordmark {
            phase = .full
            return
        }

        Task { @MainActor in
            // Phase 1: [icon] + "arz"
            try? await Task.sleep(nanoseconds: 220_000_000)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.92)) {
                phase = .qarz
            }

            // Phase 2: "-[icon]urs"
            try? await Task.sleep(nanoseconds: 320_000_000)
            withAnimation(.spring(response: 0.50, dampingFraction: 0.92)) {
                phase = .full
            }
        }
    }

    // MARK: - Your original icon (same math)

    @ViewBuilder
    private func iconView(s: CGFloat) -> some View {
        // Ratios extracted from your "dot-inside" logo (1024px master)
        let Ro = 0.34711 * s          // outer radius
        let Ri = 0.22279 * s          // inner radius
        let Rd = 0.07868 * s          // dot radius

        // gap between ring and dot (min 2px so it doesn't look like a thin outline)
        let gap = max(0.02705 * s, 2.0 / resolvedDisplayScale)
        let Rcut = Rd + gap           // notch radius

        let theta = CGFloat(39.357 * .pi / 180.0)
        let Dc = 0.31145 * s          // dot center distance from center

        let dx = Dc * cos(theta)
        let dy = Dc * sin(theta)

        ZStack {
            // Ring with real cutouts
            ZStack {
                Circle()
                    .fill(.foreground) // inherits .foregroundStyle

                    .frame(width: 2 * Ro, height: 2 * Ro)

                // Inner hole (subtract)
                Circle()
                    .fill(.black)
                    .frame(width: 2 * Ri, height: 2 * Ri)
                    .blendMode(.destinationOut)

                // Notch around dot (subtract)
                Circle()
                    .fill(.black)
                    .frame(width: 2 * Rcut, height: 2 * Rcut)
                    .offset(x: dx, y: dy)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()

            // Dot (solid)
            Circle()
                .fill(.foreground)
                .frame(width: 2 * Rd, height: 2 * Rd)
                .offset(x: dx, y: dy)
        }
        .frame(width: s, height: s)
    }
}
