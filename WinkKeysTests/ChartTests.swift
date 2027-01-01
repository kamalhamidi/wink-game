import Testing
@testable import WinkKeys

@Suite struct ChartTests {
    @Test func tileCounts() {
        #expect(Chart(song: .twinkle, bpm: 50).tiles.count == 42)
        #expect(Chart(song: .odeToJoy, bpm: 50).tiles.count == 28)
        #expect(Chart(song: .furElise, bpm: 50).tiles.count == 35)
    }

    @Test func parsesNotes() {
        #expect(Note("C4")?.midi == 60)
        #expect(Note("D#5")?.midi == 75)
        #expect(Note("A4:3")?.midi == 69)
        #expect(Note("A4:3")?.beats == 3)
        #expect(Note("C4")?.beats == 1)
        for bad in ["", "H4", "C", "C4:0", "C4:x", "C4:1:1"] { #expect(Note(bad) == nil) }
    }

    @Test(arguments: Song.all) func noLaneRunsPastThree(_ song: Song) {
        let lanes = Chart(song: song, bpm: 50).tiles.map(\.lane)
        for start in 0..<(lanes.count - 3) { #expect(Set(lanes[start...start + 3]).count == 2) }
    }

    @Test func laneRules() {
        #expect(Chart.lanes(for: [60, 62, 62, 61, 65]) == [.left, .right, .right, .left, .right])
        #expect(Chart.lanes(for: [60, 60, 60, 60, 60]) == [.left, .left, .left, .right, .right])
        #expect(Chart.lanes(for: [60, 61, 62, 63, 64, 65]) == [.left, .right, .right, .right, .left, .right])
        #expect(Chart.lanes(for: []).isEmpty)
    }

    @Test func timing() {
        #expect(Level.allCases.map(\.bpm) == [50, 66, 84])
        let chart = Chart(song: .twinkle, bpm: 50)
        #expect(chart.tiles[0].time == 3.2)
        #expect(abs(chart.tiles[1].time - 4.4) < 1e-9)
        #expect(abs(chart.tiles[7].time - chart.tiles[6].time - 2.4) < 1e-9)
        #expect(chart.tiles[0].window == 0.38)
        #expect(abs(chart.tiles[0].visibleLead - 2.76) < 1e-9)
        let fast = Chart(song: .twinkle, bpm: 84)
        #expect(abs(fast.tiles[0].window - 60.0 / 84 * 0.48) < 1e-9)
        #expect(fast.tiles[0].visibleLead == 1.9)
    }

    @Test(arguments: Level.allCases) func everyTileFallsOnAMetronomeBeat(_ level: Level) {
        for song in Song.all {
            let chart = Chart(song: song, bpm: level.bpm)
            #expect(chart.beatTimes.allSatisfy { $0 >= 0 })
            for tile in chart.tiles { #expect(chart.beatTimes.contains { abs($0 - tile.time) < 1e-6 }) }
        }
    }

    @Test(arguments: Level.allCases) func countsThreeTwoOneOnTheBeat(_ level: Level) {
        let chart = Chart(song: .twinkle, bpm: level.bpm)
        let first = chart.tiles[0].time
        #expect(chart.countIn(at: first - chart.beat * 0.5) == 1)
        #expect(chart.countIn(at: first - chart.beat) == 1)
        #expect(chart.countIn(at: first - chart.beat - 0.01) == 2)
        #expect(chart.countIn(at: first - chart.beat * 2.5) == 3)
        #expect(chart.countIn(at: first - chart.beat * 3.1) == nil)
        #expect(chart.countIn(at: first) == nil)
        #expect(chart.countIn(at: first + 5) == nil)
    }
}
