//
//  QarzQursLogo.swift
//  WePay
//
//  Created by Jakhongir Nematov on 29/01/26.
//

import SwiftUI

struct QarzQursLogo: View {
    var size: CGFloat = 60

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let s = size

        // Ratios extracted from your "dot-inside" logo (1024px master)
        let Ro = 0.34711 * s          // outer radius
        let Ri = 0.22279 * s          // inner radius
        let Rd = 0.07868 * s          // dot radius

        // gap between ring and dot (min 2px so it doesn't look like a thin outline)
        let gap = max(0.02705 * s, 2.0 / displayScale)
        let Rcut = Rd + gap           // notch radius

        let theta = CGFloat(39.357 * .pi / 180.0)
        let Dc = 0.31145 * s          // dot center distance from center

        let dx = Dc * cos(theta)
        let dy = Dc * sin(theta)

        ZStack {
            // Ring with real cutouts
            ZStack {
                Circle()
                    .fill(.foreground) // inherits .foregroundStyle(.tint) etc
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
        .accessibilityHidden(true)
    }
}


