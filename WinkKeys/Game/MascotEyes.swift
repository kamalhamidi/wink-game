import SwiftUI

/// The two cartoon eyes. They close together with the player's own. Never mirrored.
struct MascotEyes: View {
    let closedLeft: Double
    let closedRight: Double
    /// Where the pupils point, from -1 to 1. Up is negative.
    var look = CGSize.zero
    /// Above 1 for a wide-awake stare.
    var pupil = 1.0

    var body: some View {
        GeometryReader { proxy in
            let height = min(proxy.size.height, proxy.size.width / 3.05)
            HStack(spacing: height * 0.3) {
                Eye(closed: closedLeft, look: look, inward: 0.07, pupil: pupil)
                Eye(closed: closedRight, look: look, inward: -0.07, pupil: pupil)
            }
            .frame(height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

private struct Eye: View {
    let closed: Double
    let look: CGSize
    let inward: Double
    let pupil: Double

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            ZStack {
                ZStack {
                    Color.ivory
                    Circle().fill(Color.ink)
                        .overlay {
                            Circle().fill(.white).frame(width: height * 0.17).offset(x: height * 0.11, y: -height * 0.12)
                            Circle().fill(.white).frame(width: height * 0.07).offset(x: -height * 0.12, y: height * 0.11)
                        }
                        .frame(width: height * 0.58 * pupil)
                        .offset(
                            x: width * (inward + 0.16 * look.width), y: height * (0.03 + 0.15 * look.height))
                    Lid(closed: closed + 0.09).fill(Color.ink.opacity(0.16))     // the lid's shadow
                    Lid(closed: closed).fill(Color.brass)
                }
                .clipShape(Ellipse())
                Ellipse().strokeBorder(Color.ink, lineWidth: height * 0.055)
                LashLine(closed: closed)
                    .stroke(Color.ink, style: StrokeStyle(lineWidth: height * 0.07, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(1.35, contentMode: .fit)
    }
}

/// The edge of the lid: half an ellipse from corner to corner, which rolls over the eyeball as it closes.
private struct LidEdge {
    let start, control1, control2, end: CGPoint

    init(in rect: CGRect, closed: Double) {
        let middle = rect.minY + rect.height * (0.09 + 0.88 * min(1, max(0, closed)))
        let pull = rect.midY + (middle - rect.midY) * 4 / 3
        start = CGPoint(x: rect.minX, y: rect.midY)
        control1 = CGPoint(x: rect.minX, y: pull)
        control2 = CGPoint(x: rect.maxX, y: pull)
        end = CGPoint(x: rect.maxX, y: rect.midY)
    }

    func add(to path: inout Path) {
        path.move(to: start)
        path.addCurve(to: end, control1: control1, control2: control2)
    }

    func point(at t: Double) -> CGPoint {
        let u = 1 - t
        func mix(_ value: KeyPath<CGPoint, CGFloat>) -> CGFloat {
            u * u * u * start[keyPath: value] + 3 * u * u * t * control1[keyPath: value]
                + 3 * u * t * t * control2[keyPath: value] + t * t * t * end[keyPath: value]
        }
        return CGPoint(x: mix(\.x), y: mix(\.y))
    }
}

private struct Lid: Shape {
    var closed: Double
    var animatableData: Double { get { closed } set { closed = newValue } }

    func path(in rect: CGRect) -> Path {
        Path { path in
            LidEdge(in: rect, closed: closed).add(to: &path)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY - rect.height))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY - rect.height))
            path.closeSubpath()
        }
    }
}

/// The lid's dark edge, with three lashes that swing down as the eye closes.
private struct LashLine: Shape {
    var closed: Double
    var animatableData: Double { get { closed } set { closed = newValue } }

    func path(in rect: CGRect) -> Path {
        let edge = LidEdge(in: rect.insetBy(dx: rect.width * 0.02, dy: 0), closed: closed)
        let swing = min(1, max(-1, closed * 2 - 1)) * rect.height * 0.17
        return Path { path in
            edge.add(to: &path)
            for t in [0.27, 0.5, 0.73] {
                let root = edge.point(at: t)
                path.move(to: root)
                path.addLine(to: CGPoint(x: root.x + (t - 0.5) * rect.width * 0.24, y: root.y + swing))
            }
        }
    }
}

/// A life: a small open eye, or a shut one when the life is gone.
struct LifeEye: View {
    let isOpen: Bool

    var body: some View {
        ZStack {
            if isOpen {
                Ellipse().fill(Color.ivory)
                Circle().fill(Color.ink).frame(width: 8)
            } else {
                ShutEye().stroke(Color.ivory.opacity(0.55), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .frame(width: 18, height: 13)
    }
}

private struct ShutEye: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + 1, y: rect.midY - 1))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX - 1, y: rect.midY - 1), control: CGPoint(x: rect.midX, y: rect.maxY + 3))
        }
    }
}
