import Foundation

enum Side: Sendable { case left, right }

struct WinkEvent: Equatable, Sendable {
    let side: Side
    let onset: TimeInterval
}

/// One reading of the player's face. Lives in Core because calibration consumes it.
struct FaceSample: Sendable {
    let time: TimeInterval      // ARFrame.timestamp, same time base as CACurrentMediaTime()
    let blinkLeft: Double       // 0 open ... 1 closed
    let blinkRight: Double
    let smile: Double           // average of mouthSmileLeft and mouthSmileRight
    let isTracked: Bool
}

enum CalibrationFailure: Error { case noFace, leftWeak, rightWeak, sameEye }

/// What calibration learned about one player. Kept in memory only.
struct Calibration: Equatable, Sendable {
    let baseL: Double
    let baseR: Double
    let peakL: Double
    let peakR: Double
    let swapped: Bool
    let relaxedSmile: Double

    static let minimumSamples = 8
    static let minimumWink = 0.12

    static func make(
        relaxed: [FaceSample], leftWink: [FaceSample], rightWink: [FaceSample]
    ) throws(CalibrationFailure) -> Calibration {
        let relaxed = relaxed.filter(\.isTracked)
        let leftWink = leftWink.filter(\.isTracked)
        let rightWink = rightWink.filter(\.isTracked)
        guard min(relaxed.count, leftWink.count, rightWink.count) >= minimumSamples else { throw .noFace }

        let baseLeft = relaxed.map(\.blinkLeft).median
        let baseRight = relaxed.map(\.blinkRight).median

        func strongest(_ samples: [FaceSample]) -> Double {
            let sorted = samples.map { ($0.blinkLeft - baseLeft) - ($0.blinkRight - baseRight) }.sorted()
            let low = sorted.percentile(0.10)
            let high = sorted.percentile(0.90)
            return abs(low) > abs(high) ? low : high
        }

        let a = strongest(leftWink)
        let b = strongest(rightWink)
        guard abs(a) >= minimumWink else { throw .leftWeak }
        guard abs(b) >= minimumWink else { throw .rightWeak }
        guard (a < 0) != (b < 0) else { throw .sameEye }

        let swapped = a < 0
        return Calibration(
            baseL: swapped ? baseRight : baseLeft,
            baseR: swapped ? baseLeft : baseRight,
            peakL: abs(a),
            peakR: abs(b),
            swapped: swapped,
            relaxedSmile: relaxed.map(\.smile).median
        )
    }
}

struct WinkDetector: Sendable {
    var threshold = 0.5              // share of the player's own full wink; settings range 0.2...0.8
    let confirm: TimeInterval = 0.030
    private(set) var baseL = 0.1, baseR = 0.1, peakL = 0.5, peakR = 0.5, swapped = false
    private(set) var closedL = 0.0, closedR = 0.0    // 0...1, drives the on-screen eyes
    private var candidate: Side?, since: TimeInterval = 0, fired: Side?

    init(calibration: Calibration? = nil) {
        guard let calibration else { return }
        baseL = calibration.baseL
        baseR = calibration.baseR
        peakL = calibration.peakL
        peakR = calibration.peakR
        swapped = calibration.swapped
    }

    mutating func reset() { candidate = nil; fired = nil }

    mutating func update(left: Double, right: Double, time: TimeInterval) -> WinkEvent? {
        let l = (swapped ? right : left) - baseL
        let r = (swapped ? left : right) - baseR
        closedL = min(1, max(0, l / peakL)); closedR = min(1, max(0, r / peakR))
        let d = l - r
        let nL = d / peakL, nR = -d / peakR
        let side: Side? = nL > threshold ? .left : (nR > threshold ? .right : nil)
        if let f = fired, (f == .left ? nL : nR) < threshold * 0.6 { fired = nil }
        guard let side, side != fired else { candidate = nil; return nil }
        if candidate != side { candidate = side; since = time; return nil }
        guard time - since >= confirm else { return nil }
        fired = side; candidate = nil
        return WinkEvent(side: side, onset: since)
    }
}
