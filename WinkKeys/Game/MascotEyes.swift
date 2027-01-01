import SwiftUI

/// The two cartoon eyes. They close together with the player's own. Never mirrored.
struct MascotEyes: View {
    let closedLeft: Double
    let closedRight: Double

    var body: some View {
        HStack(spacing: 28) {
            Eye(closed: closedLeft, lookingRight: true)
            Eye(closed: closedRight, lookingRight: false)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

private struct Eye: View {
    let closed: Double
    let lookingRight: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            ZStack {
                Ellipse().fill(Color.ivory)
                Circle().fill(Color.ink)
                    .overlay(alignment: .topTrailing) {
                        Circle().fill(.white).frame(width: height * 0.16).padding(height * 0.08)
                    }
                    .frame(width: height * 0.56)
                    .offset(x: width * (lookingRight ? 0.08 : -0.08), y: height * 0.04)
                // The lid slides down and ends in a dark lash line.
                VStack(spacing: 0) {
                    Color.brass
                    Color.ink.frame(height: height * 0.07)
                }
                .frame(height: height * 1.5)
                .offset(y: height * (0.82 * closed - 1.10))
            }
            .frame(width: width, height: height)
            .clipShape(Ellipse())
            .overlay(Ellipse().stroke(Color.ink, lineWidth: 4))
        }
        .aspectRatio(1.35, contentMode: .fit)
    }
}
