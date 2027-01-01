import Foundation
import Testing
@testable import WinkKeys

@Suite struct TutorialEngineTests {
    /// Ode to Joy opens left, left, right, right, with tiles at 3.2, 4.4, 5.6 and 6.8 s.
    func engine(delay: TimeInterval = 0) -> TutorialEngine {
        var engine = TutorialEngine(song: .odeToJoy, delayCorrection: delay)
        engine.begin(at: 100)
        return engine
    }

    func wink(_ side: Side, _ time: TimeInterval) -> WinkEvent { WinkEvent(side: side, onset: time) }

    @Test(arguments: Song.all) func practisesBothSidesOfEverySong(_ song: Song) {
        let tiles = TutorialEngine(song: song, delayCorrection: 0).chart.tiles
        #expect(tiles.count == 4)
        #expect(Set(tiles.map(\.lane)) == [.left, .right])
        #expect(tiles.map(\.midi) == song.notes.prefix(4).map(\.midi))
    }

    @Test func aTileWaitsForAsLongAsItTakes() {
        var e = engine()
        #expect(!e.isWaiting(at: 103.1))
        #expect(e.isWaiting(at: 103.2 + 1e-6))
        #expect(e.songTime(at: 500) == 3.2)
        #expect(e.states[0] == .waiting)
        #expect(e.handle(wink(.left, 500)) == .hit(tile: 0))
        // The next tile needs its usual beat from here.
        #expect(abs(e.songTime(at: 500) - 3.2) < 1e-9)
        #expect(!e.isWaiting(at: 501.1))
        #expect(e.isWaiting(at: 501.3))
    }

    @Test func theWrongSideAndEarlyWinksCostNothing() {
        var e = engine()
        #expect(e.handle(wink(.left, 101)) == .tooEarly)
        #expect(e.handle(wink(.right, 104)) == .wrongSide)
        #expect(e.states[0] == .waiting && e.nextIndex == 0)
        #expect(e.handle(wink(.left, 105)) == .hit(tile: 0))
    }

    @Test func aWinkInsideTheWindowDoesNotHaveToWait() {
        var e = engine()
        #expect(e.handle(wink(.left, 103)) == .hit(tile: 0))
        #expect(abs(e.songTime(at: 103) - 3) < 1e-9)
    }

    @Test func endsAfterTheLastTile() {
        var e = engine()
        for (index, time) in [110.0, 120, 130, 140].enumerated() {
            #expect(!e.isOver)
            #expect(e.handle(wink(e.chart.tiles[index].lane, time)) == .hit(tile: index))
        }
        #expect(e.isOver)
        #expect(e.handle(wink(.left, 150)) == nil)
    }

    @Test func nothingHappensBeforeItBegins() {
        var e = TutorialEngine(song: .odeToJoy, delayCorrection: 0)
        #expect(e.handle(wink(.left, 50)) == nil)
        #expect(e.songTime(at: 50) == 0 && !e.isWaiting(at: 50))
    }
}

@MainActor
@Suite struct TutorialModelTests {
    @MainActor final class Learner {
        let sound = SilentSound()
        private(set) var timesDone = 0
        private(set) var model: TutorialModel!
        var now: TimeInterval = 1000
        var closed: Side?
        var tracked = true
        private(set) var messages: [TutorialModel.Message] = []

        init(needsFace: Bool = true) async {
            model = TutorialModel(
                song: .odeToJoy, calibration: nil, needsFace: needsFace, delay: 0, sound: sound, haptics: nil,
                onDone: { [weak self] in self?.timesDone += 1 })
            await model.load()
        }

        func run(_ seconds: TimeInterval) {
            for _ in 0..<Int((seconds * 60).rounded()) {
                now += 1.0 / 60
                model.receive(FaceSample(
                    time: now, blinkLeft: closed == .left ? 0.9 : 0.1, blinkRight: closed == .right ? 0.9 : 0.1,
                    smile: 0, isTracked: tracked))
                model.tick(now: now)
                if messages.last != model.message { messages.append(model.message) }
            }
        }

        func wink(_ side: Side) { closed = side; run(0.2); closed = nil; run(0.1) }
    }

    @Test func explainsEveryStepAndEndsOnce() async {
        let learner = await Learner()
        learner.run(1)
        #expect(learner.model.message == .wait)
        learner.wink(.left)
        #expect(learner.model.message == .tooEarly)
        learner.run(5)
        #expect(learner.model.message == .act(.left))
        learner.wink(.right)
        #expect(learner.model.message == .wrongSide)
        learner.run(1)
        #expect(learner.model.message == .act(.left))
        learner.wink(.left)
        #expect(learner.model.message == .hit && learner.model.progress == 0.25)
        for side in [Side.left, .right, .right] {
            learner.run(3)
            #expect(learner.model.message == .act(side))
            #expect(learner.model.nextLane == side)
            learner.wink(side)
        }
        #expect(learner.timesDone == 0)
        learner.run(1)
        #expect(learner.model.message == .done)
        learner.run(10)
        #expect(learner.timesDone == 1)
        #expect(learner.sound.notes == Song.odeToJoy.notes.prefix(4).map(\.midi))
    }

    @Test func aLostFaceOnlyAsksForIt() async {
        let learner = await Learner()
        learner.run(5)
        learner.tracked = false
        learner.run(1)
        #expect(learner.model.message == .findingFace)
        learner.run(30)
        learner.tracked = true
        learner.run(0.1)
        #expect(learner.model.message == .act(.left))
    }
}
