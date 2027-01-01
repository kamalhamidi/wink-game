import Foundation

/// The practice before the first song. Each tile stops on the hit line and waits for the right wink,
/// so nothing can be lost. Like GameEngine, it never reads a clock.
struct TutorialEngine: LaneBoard, Sendable {
    enum Event: Equatable, Sendable { case hit(tile: Int), tooEarly, wrongSide }

    static let tileCount = 4

    let chart: Chart
    let delayCorrection: TimeInterval
    private(set) var states: [GameEngine.TileState]
    private(set) var nextIndex = 0
    private var start: TimeInterval?

    /// Practises the opening of `song`, at the easiest speed.
    init(song: Song, delayCorrection: TimeInterval) {
        chart = Chart(notes: Array(song.notes.prefix(Self.tileCount)), bpm: Level.easy.bpm)
        self.delayCorrection = delayCorrection
        states = Array(repeating: .waiting, count: chart.tiles.count)
    }

    var isOver: Bool { nextIndex == chart.tiles.count }

    func songTime(at now: TimeInterval) -> TimeInterval {
        guard let start else { return 0 }
        return min(now - start, nextTile?.time ?? .infinity)
    }

    /// True while a tile sits on the hit line.
    func isWaiting(at now: TimeInterval) -> Bool {
        guard let start, let nextTile else { return false }
        return now - start >= nextTile.time
    }

    mutating func begin(at now: TimeInterval) {
        if start == nil { start = now }
    }

    mutating func handle(_ wink: WinkEvent) -> Event? {
        guard let start, wink.onset >= start, let tile = nextTile else { return nil }
        guard wink.onset - start - delayCorrection >= tile.time - tile.window else { return .tooEarly }
        guard wink.side == tile.lane else { return .wrongSide }
        // Forget the time the tile spent waiting, so the next one falls from where it stopped.
        self.start = start + max(0, wink.onset - start - tile.time)
        states[tile.id] = .hit(.perfect)
        nextIndex += 1
        return .hit(tile: tile.id)
    }
}
