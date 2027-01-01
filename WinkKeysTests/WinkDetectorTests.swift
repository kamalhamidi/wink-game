import Foundation
import Testing
@testable import WinkKeys

/// Small repeatable generator, so a failing run can be reproduced.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A lid that closes at `start`, stays shut for `hold`, then opens. `ramp` is the travel time.
func lid(_ t: Double, start: Double, hold: Double, ramp: Double = 0.06) -> Double {
    if t < start { return 0 }
    if t < start + ramp { return (t - start) / ramp }
    if t < start + ramp + hold { return 1 }
    return max(0, 1 - (t - start - ramp - hold) / ramp)
}

struct Conditions: CustomTestStringConvertible, Sendable {
    let fps: Double
    let swapped: Bool
    var testDescription: String { "\(Int(fps)) fps\(swapped ? ", eyes swapped" : "")" }
    static let all = [30.0, 60.0].flatMap { fps in [false, true].map { Conditions(fps: fps, swapped: $0) } }
}

@Suite struct WinkDetectorTests {
    static let noise = 0.02

    static func samples(
        _ conditions: Conditions, duration: Double, phase: Double = 0, seed: UInt64 = 1,
        left: (Double) -> Double, right: (Double) -> Double
    ) -> [FaceSample] {
        var random = SeededRandom(state: seed)
        return (0..<Int(duration * conditions.fps)).map { index in
            let t = Double(index) / conditions.fps + phase
            let l = left(t) + .random(in: -noise...noise, using: &random)
            let r = right(t) + .random(in: -noise...noise, using: &random)
            return FaceSample(
                time: t, blinkLeft: conditions.swapped ? r : l, blinkRight: conditions.swapped ? l : r,
                smile: 0.1, isTracked: true)
        }
    }

    /// A player who half-closes the other eye: 0.85 on the winking side, 0.3 on the other.
    static func calibration(_ c: Conditions) throws -> Calibration {
        try Calibration.make(
            relaxed: samples(c, duration: 1.5, seed: 2, left: { _ in 0.1 }, right: { _ in 0.14 }),
            leftWink: samples(c, duration: 1.5, seed: 3, left: { _ in 0.85 }, right: { _ in 0.3 }),
            rightWink: samples(c, duration: 1.5, seed: 4, left: { _ in 0.3 }, right: { _ in 0.85 }))
    }

    /// Runs the same signal at many sampling offsets and noise seeds.
    static func eventsPerRun(
        _ c: Conditions, duration: Double, left: (Double) -> Double, right: (Double) -> Double
    ) throws -> [[WinkEvent]] {
        let calibration = try calibration(c)
        return (0..<50).map { run in
            var detector = WinkDetector(calibration: calibration)
            let phase = (Double(run) + 0.5) / 50 / c.fps
            return samples(c, duration: duration, phase: phase, seed: UInt64(run + 10), left: left, right: right)
                .compactMap { detector.update(left: $0.blinkLeft, right: $0.blinkRight, time: $0.time) }
        }
    }

    @Test(arguments: Conditions.all) func leftWinkGivesOneLeftEvent(_ c: Conditions) throws {
        let runs = try Self.eventsPerRun(
            c, duration: 1.5,
            left: { 0.1 + 0.75 * lid($0, start: 0.5, hold: 0.25) },
            right: { 0.14 + 0.16 * lid($0, start: 0.5, hold: 0.25) })
        for events in runs {
            #expect(events.map(\.side) == [.left])
            #expect(events.allSatisfy { (0.5...0.6).contains($0.onset) })
        }
    }

    @Test(arguments: Conditions.all) func twoRightWinksGiveTwoRightEvents(_ c: Conditions) throws {
        func shut(_ t: Double) -> Double { lid(t, start: 0.4, hold: 0.2) + lid(t, start: 1.0, hold: 0.2) }
        let runs = try Self.eventsPerRun(
            c, duration: 2, left: { 0.1 + 0.16 * shut($0) }, right: { 0.14 + 0.71 * shut($0) })
        for events in runs { #expect(events.map(\.side) == [.right, .right]) }
    }

    /// Lids that shut within one sample, one eye leading by whole samples: up to 1 at 30 fps and
    /// 2 at 60 fps, which is 33 ms. Slower lids with a 20-33 ms lead are a known limit, see DECISIONS.md.
    @Test(arguments: Conditions.all) func blinkWithOneEyeLeadingGivesNothing(_ c: Conditions) throws {
        for leadSamples in 0...Int(c.fps / 30) {
            try expectNoWink(c, lead: Double(leadSamples) / c.fps, ramp: 1e-6)
        }
    }

    /// Ordinary blinks: lids of any speed, at most 10 ms apart, at every sampling offset.
    @Test(arguments: Conditions.all) func ordinaryBlinkGivesNothing(_ c: Conditions) throws {
        for lead in [0, 0.005, 0.010] {
            for ramp in [0.005, 0.03, 0.06, 0.1] { try expectNoWink(c, lead: lead, ramp: ramp) }
        }
    }

    func expectNoWink(_ c: Conditions, lead: Double, ramp: Double) throws {
        for leftLeads in [true, false] {
            let runs = try Self.eventsPerRun(
                c, duration: 1.2,
                left: { 0.1 + 0.8 * lid($0, start: leftLeads ? 0.5 : 0.5 + lead, hold: 0.1, ramp: ramp) },
                right: { 0.14 + 0.8 * lid($0, start: leftLeads ? 0.5 + lead : 0.5, hold: 0.1, ramp: ramp) })
            #expect(runs.allSatisfy { $0.isEmpty }, "lead \(lead), ramp \(ramp), left leads \(leftLeads)")
        }
    }

    @Test(arguments: Conditions.all) func lookingDownGivesNothing(_ c: Conditions) throws {
        let runs = try Self.eventsPerRun(
            c, duration: 3,
            left: { 0.1 + 0.5 * lid($0, start: 0.5, hold: 1.5, ramp: 0.3) },
            right: { 0.14 + 0.45 * lid($0, start: 0.5, hold: 1.5, ramp: 0.3) })
        #expect(runs.allSatisfy { $0.isEmpty })
    }

    @Test func heldWinkFiresOnceAndOnsetIsTheFirstClosedSample() {
        var detector = WinkDetector()
        var events: [WinkEvent] = []
        for index in 0..<120 {
            let time = Double(index) / 60
            if let event = detector.update(left: index < 10 ? 0.1 : 0.8, right: 0.1, time: time) { events.append(event) }
        }
        #expect(events == [WinkEvent(side: .left, onset: 10.0 / 60)])
    }

    @Test func closedValuesDriveTheEyesAndStayInRange() {
        var detector = WinkDetector()
        _ = detector.update(left: 1, right: 0, time: 0)
        #expect(detector.closedL == 1)
        #expect(detector.closedR == 0)
        _ = detector.update(left: 0.1, right: 0.35, time: 0.1)
        #expect(detector.closedL == 0)
        #expect(abs(detector.closedR - 0.5) < 1e-9)
    }

    @Test func resetForgetsAHeldWink() {
        var detector = WinkDetector()
        func hold(from start: Double) -> Int {
            (0..<6).count { detector.update(left: 0.8, right: 0.1, time: start + Double($0) / 60) != nil }
        }
        #expect(hold(from: 0) == 1)
        #expect(hold(from: 1) == 0)
        detector.reset()
        #expect(hold(from: 2) == 1)
    }
}

@Suite struct CalibrationTests {
    func list(_ left: Double, _ right: Double, count: Int = 40, tracked: Bool = true, smile: Double = 0) -> [FaceSample] {
        (0..<count).map {
            FaceSample(time: Double($0) / 60, blinkLeft: left, blinkRight: right, smile: smile, isTracked: tracked)
        }
    }

    @Test func learnsBaselinesAndPeaks() throws {
        let c = try Calibration.make(
            relaxed: list(0.1, 0.2, smile: 0.07), leftWink: list(0.9, 0.3), rightWink: list(0.2, 0.8))
        #expect(!c.swapped)
        #expect(c.baseL == 0.1 && c.baseR == 0.2)
        #expect(abs(c.peakL - 0.7) < 1e-9 && abs(c.peakR - 0.5) < 1e-9)
        #expect(c.relaxedSmile == 0.07)
    }

    @Test func learnsSwappedEyes() throws {
        let c = try Calibration.make(
            relaxed: list(0.2, 0.1), leftWink: list(0.3, 0.9), rightWink: list(0.8, 0.2))
        #expect(c.swapped)
        #expect(c.baseL == 0.1 && c.baseR == 0.2)
        #expect(abs(c.peakL - 0.7) < 1e-9 && abs(c.peakR - 0.5) < 1e-9)
    }

    @Test func ignoresAFewBadSamples() throws {
        let c = try Calibration.make(
            relaxed: list(0.1, 0.1) + list(0.9, 0.9, count: 5),
            leftWink: list(0.8, 0.1) + list(0.1, 1.0, count: 2), rightWink: list(0.1, 0.8))
        #expect(c.baseL == 0.1)
        #expect(abs(c.peakL - 0.7) < 1e-9)
    }

    @Test(arguments: 0..<3) func failsWithNoFace(_ shortList: Int) {
        var lists = [list(0.1, 0.1), list(0.8, 0.1), list(0.1, 0.8)]
        lists[shortList] = list(0.5, 0.5, count: 7) + list(0.5, 0.5, tracked: false)
        #expect(throws: CalibrationFailure.noFace) {
            try Calibration.make(relaxed: lists[0], leftWink: lists[1], rightWink: lists[2])
        }
    }

    @Test func failsWhenTheLeftWinkIsWeak() {
        #expect(throws: CalibrationFailure.leftWeak) {
            try Calibration.make(relaxed: list(0.1, 0.1), leftWink: list(0.2, 0.1), rightWink: list(0.1, 0.8))
        }
    }

    @Test func failsWhenTheRightWinkIsWeak() {
        #expect(throws: CalibrationFailure.rightWeak) {
            try Calibration.make(relaxed: list(0.1, 0.1), leftWink: list(0.8, 0.1), rightWink: list(0.1, 0.2))
        }
    }

    @Test func failsWhenTheSameEyeWinksTwice() {
        #expect(throws: CalibrationFailure.sameEye) {
            try Calibration.make(relaxed: list(0.1, 0.1), leftWink: list(0.8, 0.1), rightWink: list(0.7, 0.1))
        }
    }
}
