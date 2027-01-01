import Foundation
import Testing
@testable import WinkKeys

@Suite struct GameEngineTests {
    /// Tiles at 3.2, 4.4, 5.6 ... with a window of 0.38 s. First lanes: left, left, right, right.
    func engine(lives: Int? = 5, delay: TimeInterval = 0, start: TimeInterval = 100) -> GameEngine {
        var engine = GameEngine(chart: Chart(song: .twinkle, bpm: 50), lives: lives, delayCorrection: delay)
        engine.start(at: start)
        return engine
    }

    func wink(_ side: Side, _ time: TimeInterval) -> WinkEvent { WinkEvent(side: side, onset: time) }

    @Test func perfectAndGoodHits() {
        var e = engine()
        #expect(e.handle(wink(.left, 103.2)) == [.hit(tile: 0, judgement: .perfect, points: 102)])
        #expect(e.handle(wink(.left, 104.4 + 0.2)) == [.hit(tile: 1, judgement: .good, points: 64)])
        #expect(e.score == 166 && e.streak == 2 && e.hits == 2 && e.lives == 5)
        #expect(e.states[0] == .hit(.perfect) && e.states[1] == .hit(.good))
    }

    @Test func windowEdges() {
        for offset in [-0.379, 0.379] {
            var e = engine()
            _ = e.handle(wink(.left, 103.2 + offset))
            #expect(e.states[0] == .hit(.good))
        }
        #expect(Scoring.judge(error: 0.45, window: 1) == .perfect)
        #expect(Scoring.judge(error: -0.46, window: 1) == .good)
    }

    @Test func earlyWinkIsOnlyAnExtraWink() {
        var e = engine()
        #expect(e.handle(wink(.right, 102.8)) == [.extraWink])
        #expect(e.extraWinks == 1 && e.lives == 5 && e.states[0] == .waiting)
        _ = e.handle(wink(.left, 103.2))
        _ = e.handle(wink(.left, 103.3))
        #expect(e.extraWinks == 2 && e.streak == 1)
    }

    @Test func wrongLaneLosesTileLifeAndStreak() {
        var e = engine()
        _ = e.handle(wink(.left, 103.2))
        #expect(e.handle(wink(.right, 104.4)) == [.lost(tile: 1, reason: .wrongLane)])
        #expect(e.lives == 4 && e.streak == 0 && e.longestStreak == 1 && e.states[1] == .lost(.wrongLane))
    }

    @Test func missedTileLosesTileLifeAndStreak() {
        var e = engine()
        _ = e.handle(wink(.left, 103.2))
        #expect(e.advance(to: 104.4 + 0.38 + 0.09).isEmpty)
        #expect(e.advance(to: 104.4 + 0.38 + 0.11) == [.lost(tile: 1, reason: .missed)])
        #expect(e.lives == 4 && e.streak == 0)
    }

    @Test func winkReportedLateIsJudgedByItsOnset() {
        var e = engine()
        _ = e.advance(to: 103.2 + 0.38 + 0.05)
        #expect(e.handle(wink(.left, 103.57)) == [.hit(tile: 0, judgement: .good, points: 62)])
    }

    @Test func winkAfterAMissedWindowIsJudgedAgainstTheNextTile() {
        var e = engine()
        #expect(e.handle(wink(.left, 104.4)) ==
            [.lost(tile: 0, reason: .missed), .hit(tile: 1, judgement: .perfect, points: 102)])
    }

    @Test func delayCorrectionShiftsJudging() {
        var e = engine(delay: 0.3)
        #expect(e.handle(wink(.left, 103.5)) == [.hit(tile: 0, judgement: .perfect, points: 102)])
        #expect(abs(e.timingErrors[0]) < 1e-9)
        #expect(e.advance(to: 104.4 + 0.38 + 0.3).isEmpty)
    }

    @Test func fiveMistakesEndARhythmRound() {
        var e = engine()
        #expect(e.advance(to: 1000).count == 5)
        #expect(e.phase == .failed && e.lives == 0 && e.isOver)
        #expect(e.handle(wink(.left, 1001)).isEmpty)
    }

    @Test func unlimitedLivesRunToTheEnd() {
        var e = engine(lives: nil)
        #expect(e.advance(to: 1000).count == 42)
        #expect(e.phase == .finished && e.lives == nil && e.score == 0)
    }

    @Test(arguments: Song.all) func perfectPlayFinishes(_ song: Song) {
        let chart = Chart(song: song, bpm: 84)
        var e = GameEngine(chart: chart, lives: 5, delayCorrection: 0.06)
        e.start(at: 10)
        for tile in chart.tiles { _ = e.handle(wink(tile.lane, 10 + tile.time + 0.06)) }
        #expect(e.phase == .finished && e.hits == chart.tiles.count && e.longestStreak == chart.tiles.count)
        #expect(e.score == (1...chart.tiles.count).reduce(0) { $0 + 100 + min(50, $1 * 2) })
    }

    @Test func pauseShiftsTheClock() {
        var e = engine()
        e.pause(at: 101)
        #expect(e.songTime(at: 150) == 1)
        #expect(e.advance(to: 150).isEmpty)
        #expect(e.handle(wink(.left, 103.2)).isEmpty)
        e.resume(at: 151)
        #expect(e.pausedDuration == 50)
        #expect(e.songTime(at: 151) == 1)
        #expect(e.handle(wink(.left, 153.2)) == [.hit(tile: 0, judgement: .perfect, points: 102)])
    }

    @Test func pauseInTheMiddleOfAWindowCostsNothing() {
        var e = engine()
        e.pause(at: 103.55)
        e.resume(at: 200)
        #expect(e.advance(to: 200.9).isEmpty)
        #expect(e.handle(wink(.left, 200 + GameEngine.resumeLead)) == [.hit(tile: 0, judgement: .perfect, points: 102)])
        #expect(e.lives == 5)
    }

    @Test func winksFromBeforeTheResumeAreIgnored() {
        var e = engine()
        e.pause(at: 103)
        e.resume(at: 110)
        #expect(e.handle(wink(.left, 109.9)).isEmpty)
        #expect(e.extraWinks == 0)
    }

    @Test func repeatedPausesAddUp() {
        var e = engine()
        for start in [100.5, 110.5, 120.5] { e.pause(at: start); e.resume(at: start + 9.5) }
        #expect(abs(e.songTime(at: 130) - 1.5) < 1e-9)
        #expect(abs(e.pausedDuration - 28.5) < 1e-9)
    }

    @Test func nothingHappensBeforeTheStart() {
        var e = GameEngine(chart: Chart(song: .twinkle, bpm: 50), lives: 5, delayCorrection: 0)
        #expect(e.handle(wink(.left, 3.2)).isEmpty)
        #expect(e.advance(to: 1000).isEmpty)
        #expect(e.songTime(at: 1000) == 0 && e.phase == .ready)
    }
}

@Suite struct ScoringTests {
    @Test func points() {
        #expect(Scoring.points(.perfect, streak: 1) == 102)
        #expect(Scoring.points(.good, streak: 10) == 80)
        #expect(Scoring.points(.perfect, streak: 25) == 150)
        #expect(Scoring.points(.good, streak: 90) == 110)
    }

    @Test func stars() {
        #expect(Scoring.stars(finished: false, hits: 42, total: 42) == 0)
        #expect(Scoring.stars(finished: true, hits: 0, total: 20) == 1)
        #expect(Scoring.stars(finished: true, hits: 16, total: 20) == 1)
        #expect(Scoring.stars(finished: true, hits: 17, total: 20) == 2)
        #expect(Scoring.stars(finished: true, hits: 18, total: 20) == 2)
        #expect(Scoring.stars(finished: true, hits: 19, total: 20) == 3)
    }

    @Test func delayAdjustment() throws {
        func errors(_ value: Double, _ count: Int = 8) -> [Double] { Array(repeating: value, count: count) }
        let later = try #require(Scoring.adjustedDelay(current: 0.06, errors: errors(0.05)))
        #expect(abs(later - 0.11) < 1e-9)
        let earlier = try #require(Scoring.adjustedDelay(current: 0.06, errors: errors(-0.03)))
        #expect(abs(earlier - 0.03) < 1e-9)
        #expect(Scoring.adjustedDelay(current: 0.06, errors: errors(0.05, 7)) == nil)
        #expect(Scoring.adjustedDelay(current: 0.06, errors: errors(0.025)) == nil)
        #expect(Scoring.adjustedDelay(current: 0.06, errors: errors(0.02, 7) + [0.3]) == nil)
    }

    @Test func delayAdjustmentIsClamped() {
        #expect(Scoring.adjustedDelay(current: 0.3, errors: Array(repeating: 0.2, count: 8)) == 0.35)
        #expect(Scoring.adjustedDelay(current: 0.06, errors: Array(repeating: -0.2, count: 8)) == 0)
        #expect(Scoring.adjustedDelay(current: 0, errors: Array(repeating: -0.2, count: 8)) == nil)
    }

    @Test func median() {
        #expect([Double]().median == 0)
        #expect([3.0, 1, 2].median == 2)
        #expect([4.0, 1, 2, 3].median == 2.5)
    }
}

@Suite struct FaceLossMonitorTests {
    @Test func shortLossDoesNotPause() {
        var m = FaceLossMonitor(now: 0)
        m.observe(isTracked: false, time: 0.1)
        #expect(m.check(now: 0.69) == nil)
        m.observe(isTracked: true, time: 0.69)
        #expect(m.check(now: 1.3) == nil)
    }

    @Test func pausesAfterLossAndResumesAfterReturn() {
        var m = FaceLossMonitor(now: 0)
        m.observe(isTracked: true, time: 1)
        #expect(m.check(now: 1.71) == .lost(since: 1))
        #expect(m.check(now: 5) == nil)
        for step in 0...8 { m.observe(isTracked: true, time: 5 + Double(step) / 10) }
        #expect(m.check(now: 5.85) == nil)
        m.observe(isTracked: true, time: 5.9)
        #expect(m.check(now: 5.91) == .returned)
        #expect(!m.isLost)
    }

    @Test func losingTheFaceAgainRestartsTheWait() {
        var m = FaceLossMonitor(now: 0)
        #expect(m.check(now: 1) == .lost(since: 0))
        m.observe(isTracked: true, time: 2)
        m.observe(isTracked: false, time: 2.5)
        m.observe(isTracked: true, time: 2.6)
        #expect(m.check(now: 3.2) == nil)
        m.observe(isTracked: true, time: 3.5)
        #expect(m.check(now: 3.51) == .returned)
    }

    @Test func aSilentCameraCountsAsALostFace() {
        var m = FaceLossMonitor(now: 10)
        #expect(m.check(now: 10.7 + 1e-6) == .lost(since: 10))
    }
}
