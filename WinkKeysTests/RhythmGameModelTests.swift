import Foundation
import QuartzCore
import Testing
@testable import WinkKeys

@MainActor
final class SilentSound: SoundPlaying {
    var notes: [Int] = []
    var ticks: [TimeInterval?] = []
    func prepare(notes: Set<Int>) async {}
    func play(note midi: Int) { notes.append(midi) }
    func tick(at time: TimeInterval?) { ticks.append(time) }
}

/// Runs the model at 60 frames per second with made-up time.
@MainActor
final class Player {
    let sound = SilentSound()
    let model: RhythmGameModel
    var now: TimeInterval = 1000
    var tracked = true
    var cameraOn = true
    var plays = true
    private(set) var result: RoundResult?

    init(needsFace: Bool = true, song: Song = .odeToJoy, level: Level = .fast) async {
        model = RhythmGameModel(
            song: song, level: level, calibration: nil, needsFace: needsFace, delay: 0, sound: sound, haptics: nil)
        await model.load { [weak self] in self?.result = $0 }
    }

    func run(_ seconds: TimeInterval) {
        for _ in 0..<Int((seconds * 60).rounded()) where result == nil {
            now += 1.0 / 60
            var side: Side?
            if plays, let tile = model.engine.nextTile, abs(model.engine.songTime(at: now) - tile.time) < 0.1 {
                side = tile.lane
            }
            if cameraOn {
                model.receive(FaceSample(
                    time: now, blinkLeft: side == .left ? 0.9 : 0.1, blinkRight: side == .right ? 0.9 : 0.1,
                    smile: 0, isTracked: tracked))
            }
            model.tick(now: now)
        }
    }
}

@MainActor
@Suite struct RhythmGameModelTests {
    @Test func aPerfectRoundFinishesAndPlaysTheMelody() async {
        let player = await Player()
        player.run(60)
        #expect(player.result?.finished == true)
        #expect(player.result?.accuracy == 1)
        #expect(player.sound.notes == Song.odeToJoy.notes.map(\.midi))
        #expect(player.sound.ticks.count == player.model.engine.chart.beatTimes.count)
    }

    @Test func doingNothingLosesTheRound() async {
        let player = await Player()
        player.plays = false
        player.run(60)
        #expect(player.result?.finished == false)
        #expect(player.result?.score == 0)
        #expect(player.model.lives == 0)
    }

    @Test func theRoundWaitsForAFace() async {
        let player = await Player()
        player.tracked = false
        player.run(10)
        #expect(player.model.stage == .findingFace)
        player.tracked = true
        player.run(0.1)
        #expect(player.model.stage == .playing)
    }

    @Test(arguments: [true, false]) func losingTheFacePausesAndCostsNothing(_ cameraKeepsRunning: Bool) async {
        let player = await Player()
        player.run(6.1)
        let livesBefore = player.model.lives, hitsBefore = player.model.engine.hits
        player.tracked = false
        player.cameraOn = cameraKeepsRunning
        player.run(0.65)
        #expect(player.model.stage == .playing)
        player.run(0.1)
        #expect(player.model.stage == .paused(.faceLost))
        player.run(20)
        #expect(player.model.stage == .paused(.faceLost))
        player.tracked = true
        player.cameraOn = true
        player.run(0.85)
        #expect(player.model.stage == .paused(.faceLost))
        player.run(0.1)
        #expect(player.model.stage == .playing)
        #expect(player.model.lives == livesBefore && player.model.engine.hits == hitsBefore)
        player.run(60)
        #expect(player.result?.accuracy == 1)
    }

    @Test func anInterruptionWaitsForATap() async {
        let player = await Player()
        player.run(5)
        player.model.interrupt(now: player.now)
        player.run(30)
        #expect(player.model.stage == .paused(.interrupted))
        player.model.resumeAfterInterruption(now: player.now)
        player.run(60)
        #expect(player.result?.accuracy == 1)
    }

    @Test func anInterruptionWhileTheFaceIsLostStillWaitsForATap() async {
        let player = await Player()
        player.run(5)
        player.tracked = false
        player.run(1)
        player.model.interrupt(now: player.now)
        player.tracked = true
        player.run(5)
        #expect(player.model.stage == .paused(.interrupted))
        player.model.resumeAfterInterruption(now: player.now)
        player.run(60)
        #expect(player.result?.accuracy == 1)
    }
}

@MainActor
@Suite struct MessageTests {
    @Test(arguments: Level.allCases) func countsInBeforeTheFirstTile(_ level: Level) async {
        let player = await Player(level: level)
        player.plays = false
        var seen: [RhythmGameModel.Message] = []
        while player.model.engine.nextIndex == 0 {
            player.run(1.0 / 60)
            if player.model.message != .none, seen.last != player.model.message { seen.append(player.model.message) }
        }
        #expect(seen == [.count(3), .count(2), .count(1), .missed])
    }

    /// Winks at a fixed distance from the first tile.
    private func message(offset: TimeInterval) async -> RhythmGameModel.Message {
        let player = await Player(level: .easy)
        player.plays = false
        player.run(0.5)
        let start = player.now - player.model.engine.songTime(at: player.now)
        player.now = start + 3.2 + offset - 1.0 / 60
        for _ in 0..<5 {
            player.now += 1.0 / 60
            player.model.receive(FaceSample(
                time: player.now, blinkLeft: 0.9, blinkRight: 0.1, smile: 0, isTracked: true))
        }
        return player.model.message
    }

    @Test func aGoodHitSaysWhichWayItWasOff() async {
        #expect(await message(offset: -0.28) == .goodButEarly)
        #expect(await message(offset: 0) == .perfect)
        #expect(await message(offset: 0.28) == .goodButLate)
    }

    @Test func resumingSaysGetReady() async {
        let player = await Player()
        player.run(6)
        player.model.interrupt(now: player.now)
        player.model.resumeAfterInterruption(now: player.now)
        #expect(player.model.message == .getReady)
    }
}

@Suite struct SynthTests {
    @Test func tuning() {
        #expect(Synth.frequency(midi: 69) == 440)
        #expect(abs(Synth.frequency(midi: 60) - 261.63) < 0.01)
    }

    @Test func notesStartFastFadeOutAndNeverClip() {
        for midi in Set(Song.all.flatMap(\.notes).map(\.midi)) {
            let wave = Synth.note(midi: midi)
            let peak = wave.map(abs).max() ?? 0
            #expect(peak > 0.1 && peak < 0.5)
            #expect(wave[0] == 0)
            #expect((wave.prefix(900).map(abs).max() ?? 0) > peak * 0.8)
            #expect((wave.suffix(900).map(abs).max() ?? 1) < 0.002)
        }
    }
}

@MainActor
@Suite struct TouchFaceInputTests {
    /// Real touches through the real display link and detector.
    @Test func quickTapsBecomeSeparateWinks() async throws {
        let input = TouchFaceInput()
        try input.start()
        defer { input.stop() }
        let stream = input.samples
        let taps = Task {
            for side in [Side.left, .left, .right, .left] {
                input.press(side, at: CACurrentMediaTime())
                input.release(side)
                try? await Task.sleep(for: .milliseconds(200))
            }
            input.stop()
            _ = input.samples       // ends the first stream
        }
        var detector = WinkDetector()
        var sides: [Side] = []
        for await sample in stream {
            if let wink = detector.update(left: sample.blinkLeft, right: sample.blinkRight, time: sample.time) {
                sides.append(wink.side)
            }
        }
        await taps.value
        #expect(sides == [.left, .left, .right, .left])
    }

    /// A tap must survive a stutter that is longer than its hold time.
    @Test func aTapDuringASlowFrameStillCounts() async throws {
        let input = TouchFaceInput()
        try input.start()
        let stream = input.samples
        for side in [Side.left, .right] {
            input.press(side, at: CACurrentMediaTime())
            input.release(side)
            freeze(milliseconds: 120)
            try await Task.sleep(for: .milliseconds(100))
        }
        input.stop()
        _ = input.samples
        var detector = WinkDetector()
        var sides: [Side] = []
        for await sample in stream {
            if let wink = detector.update(left: sample.blinkLeft, right: sample.blinkRight, time: sample.time) {
                sides.append(wink.side)
            }
        }
        #expect(sides == [.left, .right])
    }

    private func freeze(milliseconds: UInt32) { usleep(milliseconds * 1000) }
}
