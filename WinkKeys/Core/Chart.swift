import Foundation

enum Level: String, CaseIterable, Identifiable, Sendable {
    case easy, medium, fast

    var id: String { rawValue }

    var bpm: Double {
        switch self {
        case .easy: 50
        case .medium: 66
        case .fast: 84
        }
    }
}

struct Tile: Identifiable, Equatable, Sendable {
    let id: Int                     // index in the chart
    let midi: Int
    let lane: Side
    let time: TimeInterval          // seconds after the round starts
    let window: TimeInterval        // hit window on each side of `time`
    let visibleLead: TimeInterval   // how long before `time` the tile appears
}

struct Chart: Equatable, Sendable {
    static let leadIn: TimeInterval = 3.2
    static let hitLine = 0.68       // share of the play height, from the top
    static let longestRun = 3
    static let countInBeats = 3

    let tiles: [Tile]
    let beatTimes: [TimeInterval]   // one metronome tick each
    let beat: TimeInterval

    init(song: Song, bpm: Double) { self.init(notes: song.notes, bpm: bpm) }

    init(notes: [Note], bpm: Double) {
        let beat = 60 / bpm
        self.beat = beat
        let lanes = Self.lanes(for: notes.map(\.midi))
        var time = Self.leadIn
        var tiles: [Tile] = []
        for (index, note) in notes.enumerated() {
            tiles.append(Tile(
                id: index, midi: note.midi, lane: lanes[index], time: time,
                window: Self.window(beat: beat), visibleLead: Self.visibleLead(beat: beat)))
            time += note.beats * beat
        }
        self.tiles = tiles

        let beatsBefore = Int(Self.leadIn / beat)
        let beatsAfter = Int((((tiles.last?.time ?? Self.leadIn) - Self.leadIn) / beat).rounded())
        beatTimes = (-beatsBefore...beatsAfter).map { Self.leadIn + Double($0) * beat }
    }

    /// 3, 2, 1: the whole beats left before the first tile. Nil before and after that.
    func countIn(at songTime: TimeInterval) -> Int? {
        guard let first = tiles.first, songTime < first.time else { return nil }
        let beatsLeft = Int(((first.time - songTime) / beat - 1e-6).rounded(.up))
        return (1...Self.countInBeats).contains(beatsLeft) ? beatsLeft : nil
    }

    static func window(beat: TimeInterval) -> TimeInterval { min(0.38, beat * 0.48) }
    static func visibleLead(beat: TimeInterval) -> TimeInterval { max(1.9, beat * 2.3) }

    /// First note left, higher goes right, lower goes left, repeats stay. Never more than 3 in a row.
    static func lanes(for notes: [Int]) -> [Side] {
        var lanes: [Side] = []
        var run = 0
        for (index, note) in notes.enumerated() {
            guard let previous = lanes.last else { lanes.append(.left); run = 1; continue }
            var lane = previous
            if note > notes[index - 1] { lane = .right }
            if note < notes[index - 1] { lane = .left }
            if lane == previous && run == longestRun { lane = previous == .left ? .right : .left }
            run = lane == previous ? run + 1 : 1
            lanes.append(lane)
        }
        return lanes
    }
}
