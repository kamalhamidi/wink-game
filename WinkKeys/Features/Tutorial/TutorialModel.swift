import Foundation
import Observation

/// Runs the practice: each tile waits on the hit line until the player winks the right eye.
@MainActor
@Observable
final class TutorialModel: LaneDriver {
    enum Message: Equatable { case findingFace, wait, act(Side), tooEarly, wrongSide, hit, done }

    private static let noticeTime: TimeInterval = 0.8       // how long an answer stays on screen
    private static let farewellTime: TimeInterval = 1.6

    private(set) var message = Message.findingFace
    private(set) var messageCount = 0
    private(set) var closedLeft = 0.0
    private(set) var closedRight = 0.0
    private(set) var nextLane: Side?
    private(set) var progress = 0.0
    let needsFace: Bool

    @ObservationIgnored private var engine: TutorialEngine
    @ObservationIgnored private var detector: WinkDetector
    @ObservationIgnored private var isLoaded = false
    @ObservationIgnored private var hasBegun = false
    @ObservationIgnored private var isFinished = false
    @ObservationIgnored private var lastFace: TimeInterval?
    @ObservationIgnored private var noticeEnds: TimeInterval?
    @ObservationIgnored private var farewellEnds: TimeInterval?
    private let song: Song
    private let sound: any SoundPlaying
    private let haptics: Haptics?
    private let onDone: () -> Void

    var board: any LaneBoard { engine }

    init(
        song: Song, calibration: Calibration?, needsFace: Bool, delay: TimeInterval, sound: any SoundPlaying,
        haptics: Haptics?, onDone: @escaping () -> Void
    ) {
        self.song = song
        self.needsFace = needsFace
        self.sound = sound
        self.haptics = haptics
        self.onDone = onDone
        engine = TutorialEngine(song: song, delayCorrection: delay)
        detector = WinkDetector(calibration: calibration)
        nextLane = engine.nextTile?.lane
    }

    func load() async {
        await sound.prepare(notes: Set(song.notes.map(\.midi)))
        haptics?.prepare()
        isLoaded = true
    }

    func receive(_ sample: FaceSample) {
        guard sample.isTracked else { detector.reset(); return }
        lastFace = sample.time
        let wink = detector.update(left: sample.blinkLeft, right: sample.blinkRight, time: sample.time)
        if closedLeft != detector.closedL { closedLeft = detector.closedL }
        if closedRight != detector.closedR { closedRight = detector.closedR }
        guard let wink, let event = engine.handle(wink) else { return }
        switch event {
        case .hit(let tile):
            sound.play(note: engine.chart.tiles[tile].midi)
            haptics?.hit()
            nextLane = engine.nextTile?.lane
            progress = Double(engine.nextIndex) / Double(engine.chart.tiles.count)
            say(.hit)
        case .tooEarly:
            say(.tooEarly)
        case .wrongSide:
            haptics?.mistake()
            say(.wrongSide)
        }
        noticeEnds = sample.time + Self.noticeTime
    }

    func tick(now: TimeInterval) {
        guard isLoaded, !isFinished, let lastFace else { return }
        if let farewellEnds, now >= farewellEnds {
            isFinished = true
            onDone()
            return
        }
        if !hasBegun {
            hasBegun = true
            engine.begin(at: now)
        }
        // A tile that waits cannot be missed, so a lost face only needs a word.
        if needsFace && now - lastFace >= FaceLossMonitor.lossDelay { show(.findingFace); return }
        if let noticeEnds, now < noticeEnds { return }
        if engine.isOver {
            show(.done)
            if farewellEnds == nil { farewellEnds = now + Self.farewellTime }
        } else if engine.isWaiting(at: now), let nextLane {
            show(.act(nextLane))
        } else {
            show(.wait)
        }
    }

    private func show(_ newMessage: Message) { if message != newMessage { say(newMessage) } }

    private func say(_ newMessage: Message) {
        message = newMessage
        messageCount += 1
    }
}
