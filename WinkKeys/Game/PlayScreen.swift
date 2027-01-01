import SpriteKit
import SwiftUI

/// The layout shared by the game and the practice: header, message, piano keys and eyes.
struct PlayScreen<Header: View, Message: View, Overlay: View>: View {
    let driver: any LaneDriver
    /// The input that receives touches, or nil when touches should not count.
    let touch: TouchFaceInput?
    @ViewBuilder let header: Header
    @ViewBuilder let message: Message
    @ViewBuilder let overlay: Overlay

    @State private var scene = LaneScene()
    @State private var isDrawn = false

    var body: some View {
        ZStack {
            Color.feltRed.ignoresSafeArea()
            if let touch { TouchPad(input: touch).ignoresSafeArea() }
            VStack(spacing: 0) {
                header
                message
                    .frame(height: 40)
                    .allowsHitTesting(false)
                PianoRail().padding(.horizontal, -12).allowsHitTesting(false)
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .overlay { if !isDrawn { StillKeys() } }
                    .background(Color.deepRed.padding(.horizontal, -12))
                    .allowsHitTesting(false)        // touches go through to the touch pad
                    .accessibilityHidden(true)
                    .overlay { overlay }
                LiveEyes(driver: driver)
                    .frame(height: 78)
                    .padding(.vertical, 10)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 12)
        }
        .foregroundStyle(Color.ivory)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
        .onAppear {
            scene.onFirstFrame = { isDrawn = true }
            scene.driver = driver
        }
    }
}

/// Covers the moment before SpriteKit draws, which would otherwise flash grey.
private struct StillKeys: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<2, id: \.self) { _ in
                UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22).fill(Color.ivory)
            }
        }
        .padding(.bottom, 12)
        .background(Color.deepRed)
    }
}

/// The camera in the middle, inside a ring that shows progress, with room on both sides.
struct PlayHeader<Leading: View, Camera: View, Trailing: View>: View {
    let progress: Double
    @ViewBuilder let leading: Leading
    @ViewBuilder let camera: Camera
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ZStack(alignment: .top) {
            camera
                .frame(width: 84, height: 84)
                .clipShape(Circle())
                .padding(7)
                .background(Color.deepRed, in: Circle())
                .overlay {
                    Circle().inset(by: 2.5)
                        .trim(from: 0, to: progress)
                        .stroke(Color.brass, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.3), value: progress)
                }
                .allowsHitTesting(false)
            HStack(alignment: .top) {
                leading
                Spacer()
                trailing
            }
        }
    }
}

extension View {
    /// One line that jumps a little every time `count` changes.
    func popping(_ count: Int) -> some View { lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 20).modifier(Pop(count: count)) }
}

private struct Pop: ViewModifier {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: count) { [reduceMotion] content, scale in
            content.scaleEffect(reduceMotion ? 1 : scale)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1.12, duration: 0.07)
                SpringKeyframe(1, duration: 0.25, spring: .snappy)
            }
        }
    }
}

/// Reads the fast-changing eye values on its own, so the rest of the screen is not redrawn.
/// The pupils look up at the lane of the next tile.
private struct LiveEyes: View {
    let driver: any LaneDriver

    private var look: CGSize {
        switch driver.nextLane {
        case .left: CGSize(width: -0.8, height: -0.7)
        case .right: CGSize(width: 0.8, height: -0.7)
        case nil: .zero
        }
    }

    var body: some View {
        LookingEyes(driver: driver, look: look).animation(.snappy(duration: 0.2), value: driver.nextLane)
    }
}

private struct LookingEyes: View {
    let driver: any LaneDriver
    let look: CGSize
    var body: some View { MascotEyes(closedLeft: driver.closedLeft, closedRight: driver.closedRight, look: look) }
}
