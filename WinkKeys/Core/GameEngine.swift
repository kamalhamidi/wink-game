import Foundation

/// What the falling tiles show: the real game, or the tutorial.
protocol LaneBoard {
    var chart: Chart { get }
    var states: [GameEngine.TileState] { get }
    var nextIndex: Int { get }              // earliest tile still waiting
    var isOver: Bool { get }
    func songTime(at now: TimeInterval) -> TimeInterval
}

extension LaneBoard {
    var nextTile: Tile? { nextIndex < chart.tiles.count ? chart.tiles[nextIndex] : nil }
}

/// Judges one round. It never reads a clock: every call passes the time in.
struct GameEngine: LaneBoard, Sendable {
    enum Phase: Equatable, Sendable { case ready, running, paused, finished, failed }
    enum Loss: Equatable, Sendable { case wrongLane, missed }
    enum TileState: Equatable, Sendable { case waiting, hit(Judgement), lost(Loss) }
    enum Event: Equatable, Sendable {
        case hit(tile: Int, judgement: Judgement, points: Int)
        case lost(tile: Int, reason: Loss)
        case extraWink
    }

    /// A wink is reported a little after its onset, so misses are declared this much later.
    /// It does not widen the hit window: winks are always judged by their onset.
    static let reportingGrace: TimeInterval = 0.100
    /// After a pause the next tile is at least this far from the hit line.
    static let resumeLead: TimeInterval = 1.0

    let chart: Chart
    let delayCorrection: TimeInterval
    private(set) var phase = Phase.ready
    private(set) var states: [TileState]
    private(set) var score = 0
    private(set) var streak = 0
    private(set) var longestStreak = 0
    private(set) var extraWinks = 0
    private(set) var lives: Int?            // nil means the player cannot run out
    private(set) var timingErrors: [TimeInterval] = []
    private(set) var nextIndex = 0          // earliest tile still waiting
    private(set) var pausedDuration: TimeInterval = 0
    private var roundStart: TimeInterval = 0
    private var frozenTime: TimeInterval = 0
    private var acceptsWinksFrom: TimeInterval = 0

    init(chart: Chart, lives: Int?, delayCorrection: TimeInterval) {
        self.chart = chart
        self.lives = lives
        self.delayCorrection = delayCorrection
        states = Array(repeating: .waiting, count: chart.tiles.count)
    }

    var hits: Int { timingErrors.count }
    var isOver: Bool { phase == .finished || phase == .failed }

    /// Song position at `now`, for drawing and for the metronome.
    func songTime(at now: TimeInterval) -> TimeInterval {
        switch phase {
        case .ready: 0
        case .paused: frozenTime
        case .running, .finished, .failed: now - roundStart - pausedDuration
        }
    }

    mutating func start(at now: TimeInterval) {
        guard phase == .ready else { return }
        roundStart = now
        acceptsWinksFrom = now
        phase = .running
    }

    /// `time` may be in the past: a lost face pauses from the moment it disappeared.
    mutating func pause(at time: TimeInterval) {
        guard phase == .running else { return }
        frozenTime = songTime(at: time)
        if let nextTile { frozenTime = min(frozenTime, nextTile.time - Self.resumeLead) }
        phase = .paused
    }

    mutating func resume(at now: TimeInterval) {
        guard phase == .paused else { return }
        pausedDuration = now - roundStart - frozenTime
        acceptsWinksFrom = now
        phase = .running
    }

    mutating func handle(_ wink: WinkEvent) -> [Event] {
        guard phase == .running, wink.onset >= acceptsWinksFrom else { return [] }
        let judgedTime = wink.onset - roundStart - delayCorrection - pausedDuration
        var events = loseTiles(endingBefore: judgedTime)
        guard phase == .running, let tile = nextTile else { return events }

        let error = judgedTime - tile.time
        if error < -tile.window {
            extraWinks += 1
            events.append(.extraWink)
        } else if wink.side == tile.lane {
            streak += 1
            longestStreak = max(longestStreak, streak)
            let judgement = Scoring.judge(error: error, window: tile.window)
            let points = Scoring.points(judgement, streak: streak)
            score += points
            timingErrors.append(error)
            states[tile.id] = .hit(judgement)
            moveToNextTile()
            events.append(.hit(tile: tile.id, judgement: judgement, points: points))
        } else {
            events.append(lose(tile, reason: .wrongLane))
        }
        return events
    }

    /// Loses every tile whose window has passed by `now`.
    mutating func advance(to now: TimeInterval) -> [Event] {
        guard phase == .running else { return [] }
        return loseTiles(endingBefore: songTime(at: now) - delayCorrection - Self.reportingGrace)
    }

    private mutating func loseTiles(endingBefore time: TimeInterval) -> [Event] {
        var events: [Event] = []
        while phase == .running, let tile = nextTile, tile.time + tile.window < time {
            events.append(lose(tile, reason: .missed))
        }
        return events
    }

    private mutating func lose(_ tile: Tile, reason: Loss) -> Event {
        states[tile.id] = .lost(reason)
        streak = 0
        moveToNextTile()
        if let remaining = lives {
            lives = remaining - 1
            if remaining <= 1 { phase = .failed }
        }
        return .lost(tile: tile.id, reason: reason)
    }

    private mutating func moveToNextTile() {
        nextIndex += 1
        if nextIndex == chart.tiles.count { phase = .finished }
    }
}

/// Decides when a missing face should pause the game and when play may resume.
struct FaceLossMonitor: Sendable {
    enum Change: Equatable, Sendable { case lost(since: TimeInterval), returned }

    static let lossDelay: TimeInterval = 0.7
    static let returnDelay: TimeInterval = 0.9

    private(set) var isLost = false
    private(set) var lastTracked: TimeInterval
    private var returnedAt: TimeInterval?

    init(now: TimeInterval) { lastTracked = now }

    mutating func observe(isTracked: Bool, time: TimeInterval) {
        guard isTracked else { returnedAt = nil; return }
        lastTracked = max(lastTracked, time)
        if isLost && returnedAt == nil { returnedAt = time }
    }

    /// Also covers a camera that stops sending samples altogether.
    mutating func check(now: TimeInterval) -> Change? {
        if !isLost {
            guard now - lastTracked >= Self.lossDelay else { return nil }
            isLost = true
            returnedAt = nil
            return .lost(since: lastTracked)
        }
        if now - lastTracked >= Self.lossDelay { returnedAt = nil }
        guard let returnedAt, now - returnedAt >= Self.returnDelay else { return nil }
        isLost = false
        return .returned
    }
}
