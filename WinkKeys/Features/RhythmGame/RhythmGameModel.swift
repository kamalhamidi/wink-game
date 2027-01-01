import Foundation
import Observation

struct RoundResult: Equatable {
    let finished: Bool
    let score: Int
    let hits: Int
    let total: Int
    let longestStreak: Int
    let extraWinks: Int
    /// Set when the round showed that the delay correction should change.
    let newDelay: TimeInterval?

    var accuracy: Double { total == 0 ? 0 : Double(hits) / Double(total) }
}

/// Connects the input, the engine and the sounds for one round. Time arrives through `tick`.
@MainActor
@Observable
final class RhythmGameModel: LaneDriver {
    enum Stage: Equatable { case loading, findingFace, playing, paused(PauseReason), over }
    enum PauseReason: Equatable { case faceLost, interrupted }
    enum Message: Equatable { case none, perfect, good, wrongEye, missed }

    private static let tickLookahead: TimeInterval = 0.1

    let song: Song
    private(set) var stage = Stage.loading
    private(set) var message = Message.none
    private(set) var score = 0
    private(set) var streak = 0
    private(set) var lives: Int
    private(set) var closedLeft = 0.0
    private(set) var closedRight = 0.0

    @ObservationIgnored private(set) var engine: GameEngine
    @ObservationIgnored private var detector: WinkDetector
    @ObservationIgnored private var faceMonitor: FaceLossMonitor?
    @ObservationIgnored private var sawFace = false
    @ObservationIgnored private var nextBeat = 0
    @ObservationIgnored private var onOver: ((RoundResult) -> Void)?
    #if DEBUG
    /// Live detector numbers for tuning on a device.
    private(set) var readout = ""
    @ObservationIgnored private var sampleTimes: [TimeInterval] = []
    #endif
    private let needsFace: Bool
    private let sound: any SoundPlaying
    private let haptics: Haptics?

    /// `needsFace` is false in touch mode, where the input can never be lost.
    init(
        song: Song, level: Level, calibration: Calibration?, needsFace: Bool, delay: TimeInterval,
        sound: any SoundPlaying, haptics: Haptics?
    ) {
        self.song = song
        self.needsFace = needsFace
        self.sound = sound
        self.haptics = haptics
        lives = Scoring.rhythmLives
        engine = GameEngine(
            chart: Chart(song: song, bpm: level.bpm), lives: Scoring.rhythmLives, delayCorrection: delay)
        detector = WinkDetector(calibration: calibration)
    }

    func load(onOver: @escaping (RoundResult) -> Void) async {
        self.onOver = onOver
        await sound.prepare(notes: Set(song.notes.map(\.midi)))
        haptics?.prepare()
        if stage == .loading { stage = .findingFace }
    }

    func receive(_ sample: FaceSample) {
        faceMonitor?.observe(isTracked: sample.isTracked, time: sample.time)
        guard sample.isTracked else { detector.reset(); return }
        sawFace = true
        let wink = detector.update(left: sample.blinkLeft, right: sample.blinkRight, time: sample.time)
        if closedLeft != detector.closedL { closedLeft = detector.closedL }
        if closedRight != detector.closedR { closedRight = detector.closedR }
        if let wink { show(engine.handle(wink)) }
        #if DEBUG
        if needsFace { updateReadout(sample) }
        #endif
    }

    #if DEBUG
    private func updateReadout(_ sample: FaceSample) {
        sampleTimes.append(sample.time)
        guard sampleTimes.count == 15 else { return }
        let fps = 14 / max(0.001, sample.time - sampleTimes[0])
        sampleTimes = []
        func text(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }
        readout = "L \(text(sample.blinkLeft)) R \(text(sample.blinkRight))  base \(text(detector.baseL)) \(text(detector.baseR))"
            + "  peak \(text(detector.peakL)) \(text(detector.peakR))\(detector.swapped ? " swapped" : "")  \(Int(fps.rounded())) fps"
            + "\nextra \(engine.extraWinks)  timing \(Int((engine.timingErrors.median * 1000).rounded())) ms"
            + "  correction \(Int((engine.delayCorrection * 1000).rounded())) ms"
    }
    #endif

    func tick(now: TimeInterval) {
        switch stage {
        case .loading, .over, .paused(.interrupted):
            return
        case .findingFace:
            guard sawFace else { return }
            engine.start(at: now)
            if needsFace { faceMonitor = FaceLossMonitor(now: now) }
            stage = .playing
        case .playing, .paused(.faceLost):
            break
        }

        switch faceMonitor?.check(now: now) {
        case .lost(let since):
            engine.pause(at: since)
            detector.reset()
            stage = .paused(.faceLost)
        case .returned:
            resume(at: now)
        case nil:
            break
        }

        guard stage == .playing else { return }
        playBeats(now: now)
        // While the face is missing, wait for proof before calling a tile missed.
        show(engine.advance(to: min(now, faceMonitor?.lastTracked ?? now)))
    }

    /// Phone calls, backgrounding and anything else that makes the app inactive.
    func interrupt(now: TimeInterval) {
        switch stage {
        case .playing: engine.pause(at: now)
        case .paused(.faceLost): break
        default: return
        }
        detector.reset()
        stage = .paused(.interrupted)
    }

    func resumeAfterInterruption(now: TimeInterval) {
        guard stage == .paused(.interrupted) else { return }
        if needsFace { faceMonitor = FaceLossMonitor(now: now) }
        resume(at: now)
    }

    private func resume(at now: TimeInterval) {
        detector.reset()
        engine.resume(at: now)
        let songTime = engine.songTime(at: now)
        nextBeat = engine.chart.beatTimes.firstIndex { $0 > songTime } ?? engine.chart.beatTimes.count
        message = .none
        stage = .playing
    }

    private func playBeats(now: TimeInterval) {
        let beats = engine.chart.beatTimes
        let songTime = engine.songTime(at: now)
        while nextBeat < beats.count, beats[nextBeat] - songTime < Self.tickLookahead {
            let wait = beats[nextBeat] - songTime
            if wait > -Self.tickLookahead { sound.tick(at: wait > 0 ? now + wait : nil) }
            nextBeat += 1
        }
    }

    private func show(_ events: [GameEngine.Event]) {
        guard !events.isEmpty else { return }
        for event in events {
            switch event {
            case .hit(let tile, let judgement, _):
                sound.play(note: engine.chart.tiles[tile].midi)
                haptics?.hit()
                message = judgement == .perfect ? .perfect : .good
            case .lost(_, let reason):
                haptics?.mistake()
                message = reason == .wrongLane ? .wrongEye : .missed
            case .extraWink:
                break
            }
        }
        score = engine.score
        streak = engine.streak
        lives = engine.lives ?? 0
        if engine.isOver { finish() }
    }

    private func finish() {
        stage = .over
        let result = RoundResult(
            finished: engine.phase == .finished, score: engine.score, hits: engine.hits,
            total: engine.chart.tiles.count, longestStreak: engine.longestStreak, extraWinks: engine.extraWinks,
            newDelay: Scoring.adjustedDelay(current: engine.delayCorrection, errors: engine.timingErrors))
        onOver?(result)
        onOver = nil
    }
}
