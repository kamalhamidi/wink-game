import QuartzCore

/// Turns touches on the left or right half of the screen into blink samples.
@MainActor
final class TouchFaceInput: NSObject, FaceInput {
    /// A quick tap is held this long, so that the wink detector can confirm it.
    private static let minimumHold: TimeInterval = 0.05
    private static let openEye = 0.1
    private static let closedEye = 0.9

    private let channel = SampleChannel()
    private var link: CADisplayLink?
    private var side: Side?             // the latest touch wins
    private var pressedAt: TimeInterval = 0
    private var isPressed = false
    private var lastTime: TimeInterval = 0

    var samples: AsyncStream<FaceSample> { channel.makeStream() }

    func start() throws {
        guard link == nil else { return }
        side = nil
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    /// `time` is the touch timestamp, on the same time base as CACurrentMediaTime().
    func press(_ newSide: Side, at time: TimeInterval) {
        guard link != nil else { return }
        endTap(at: time)
        send(at: time)                  // open first, so that repeated taps count separately
        side = newSide
        pressedAt = time
        isPressed = true
        send(at: time)
    }

    func release(_ oldSide: Side) {
        if side == oldSide { isPressed = false }
    }

    @objc private func tick() {
        let now = CACurrentMediaTime()
        if !isPressed && now - pressedAt >= Self.minimumHold { endTap(at: now) }
        send(at: now)
    }

    /// Reports the closed eye once more before opening it. Without this, a tap would vanish
    /// when a slow frame skips over its whole hold time.
    private func endTap(at time: TimeInterval) {
        guard side != nil else { return }
        send(at: min(time, pressedAt + Self.minimumHold))
        side = nil
    }

    private func send(at time: TimeInterval) {
        lastTime = max(lastTime, time)
        channel.send(FaceSample(
            time: lastTime,
            blinkLeft: side == .left ? Self.closedEye : Self.openEye,
            blinkRight: side == .right ? Self.closedEye : Self.openEye,
            smile: 0, isTracked: true))
    }
}
