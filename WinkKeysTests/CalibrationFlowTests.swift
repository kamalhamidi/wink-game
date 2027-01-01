import QuartzCore
import SwiftUI
import Testing
@testable import WinkKeys

/// A pretend camera. Tests decide what it sees.
@MainActor
final class ScriptedFaceInput: FaceInput {
    private let channel = SampleChannel()
    private(set) var isRunning = false
    var failsToStart = false
    var time: TimeInterval = CACurrentMediaTime()
    var samples: AsyncStream<FaceSample> { channel.makeStream() }

    func start() throws {
        if failsToStart { throw FaceInputError.unsupported }
        isRunning = true
    }
    func stop() { isRunning = false }

    func send(seconds: TimeInterval, left: Double = 0.1, right: Double = 0.1, tracked: Bool = true) async {
        for index in 0..<Int((seconds * 60).rounded()) {
            time += 1.0 / 60
            channel.send(FaceSample(time: time, blinkLeft: left, blinkRight: right, smile: 0.05, isTracked: tracked))
            if index.isMultiple(of: 20) { try? await Task.sleep(for: .milliseconds(2)) }
        }
        try? await Task.sleep(for: .milliseconds(20))
    }

    /// Steps last 2.2, 2.4 and 2.6 s. The player reacts 0.4 s after each new instruction.
    func calibrate(swapped: Bool = false, leftWink: Double = 0.85) async {
        await send(seconds: 2.6)
        await send(seconds: 2.4, left: swapped ? 0.1 : leftWink, right: swapped ? leftWink : 0.1)
        await send(seconds: 2.3, left: swapped ? 0.85 : 0.1, right: swapped ? 0.1 : 0.85)
    }
}

@MainActor
@Suite struct CalibrationModelTests {
    @MainActor final class Log { var steps = 0; var calibration: Calibration? }

    func make() -> (CalibrationModel, Log) {
        let log = Log()
        let model = CalibrationModel(onStep: { log.steps += 1 }, onDone: { log.calibration = $0 })
        model.start()
        return (model, log)
    }

    func feed(_ model: CalibrationModel, from: Double, to: Double, left: Double = 0.1, right: Double = 0.1, tracked: Bool = true) {
        for frame in Int(from * 60)..<Int(to * 60) {
            model.receive(FaceSample(
                time: Double(frame) / 60, blinkLeft: left, blinkRight: right, smile: 0, isTracked: tracked))
        }
    }

    @Test func stepsFollowTheSchedule() {
        let (model, log) = make()
        feed(model, from: 0, to: 2.15)
        #expect(model.state == .running(.relax) && log.steps == 1)
        feed(model, from: 2.15, to: 4.5, left: 0.8)
        #expect(model.state == .running(.left) && log.steps == 2)
        #expect(model.progress > 0.55 && model.progress < 0.7)
        feed(model, from: 4.5, to: 7.1, right: 0.8)
        #expect(model.state == .running(.right) && log.steps == 3)
        feed(model, from: 7.1, to: 7.5, right: 0.8)
        #expect(model.state == .done)
        #expect(log.calibration?.swapped == false)
        #expect(abs((log.calibration?.peakL ?? 0) - 0.7) < 0.01)
    }

    @Test func waitsForAFaceThenGivesUp() {
        let (model, log) = make()
        feed(model, from: 0, to: 3.9, tracked: false)
        #expect(model.state == .running(.relax) && log.steps == 0)
        feed(model, from: 3.9, to: 4.2, tracked: false)
        #expect(model.state == .failed(.noFace))
        model.start()
        #expect(model.state == .running(.relax) && model.progress == 0)
    }

    @Test func aFaceThatLeavesFailsWithNoFace() {
        let (model, _) = make()
        feed(model, from: 0, to: 3)
        feed(model, from: 3, to: 7.5, tracked: false)
        #expect(model.state == .failed(.noFace))
    }

    @Test func aLongInterruptionStartsAgain() {
        let (model, _) = make()
        feed(model, from: 0, to: 4, left: 0.5)
        feed(model, from: 60, to: 60.1)
        #expect(model.state == .running(.relax))
        #expect(model.progress < 0.05)
    }

    @Test func aSilentCameraFails() async throws {
        let (model, _) = make()
        try await Task.sleep(for: .seconds(5.5))
        #expect(model.state == .failed(.noFace))
    }
}

@MainActor
final class MemoryStore: SaveStore {
    var knowsTouch = true
    var knowsWinking = true
}

@MainActor
@Suite struct RhythmFlowTests {
    let saves = MemoryStore()
    let router: AppRouter
    let camera = ScriptedFaceInput()

    init() { router = AppRouter(saves: saves) }

    func flow(permission: Bool = true, supported: Bool = true) -> RhythmFlow {
        RhythmFlow(
            song: .odeToJoy, level: .fast, router: router, sound: SilentSound(), lastNote: .zero,
            usesTouch: false, askForCamera: { permission }, makeInput: { supported ? self.camera : nil })
    }

    func settle() async { try? await Task.sleep(for: .milliseconds(50)) }

    @Test func unsupportedPhonesAreToldSo() async {
        let flow = flow(supported: false)
        await flow.run()
        guard case .unsupported = flow.stage else { Issue.record("\(flow.stage)"); return }
        camera.failsToStart = true
        let second = self.flow()
        await second.run()
        guard case .unsupported = second.stage else { Issue.record("\(second.stage)"); return }
    }

    @Test func aRefusedCameraIsExplainedAndNeverStarted() async {
        let flow = flow(permission: false)
        await flow.run()
        guard case .cameraDenied = flow.stage else { Issue.record("\(flow.stage)"); return }
        #expect(!camera.isRunning)
    }

    @Test(arguments: [false, true]) func calibratesPlaysAndStopsTheCamera(_ swapped: Bool) async {
        let flow = flow()
        let running = Task { await flow.run() }
        defer { running.cancel() }
        await settle()
        guard case .calibrating = flow.stage else { Issue.record("\(flow.stage)"); return }
        await camera.calibrate(swapped: swapped)
        #expect(router.calibration?.swapped == swapped)
        guard case .playing(let game) = flow.stage else { Issue.record("\(flow.stage)"); return }
        await settle()

        // Play the whole song with winks, in fast forward.
        while !game.engine.isOver {
            camera.time += 1.0 / 60
            var side: Side?
            if let tile = game.engine.nextTile,
               abs(game.engine.songTime(at: camera.time) - tile.time - 0.06) < 0.1 { side = tile.lane }
            let closed: Side? = swapped ? side.map { $0 == .left ? .right : .left } : side
            game.receive(FaceSample(
                time: camera.time, blinkLeft: closed == .left ? 0.85 : 0.1, blinkRight: closed == .right ? 0.85 : 0.1,
                smile: 0, isTracked: true))
            game.tick(now: camera.time)
        }
        await settle()
        guard case .results(let result) = flow.stage else { Issue.record("\(flow.stage)"); return }
        #expect(result.finished && result.accuracy == 1)
        #expect(!camera.isRunning)
    }

    @Test func aWeakWinkFailsAndCanBeTriedAgain() async {
        let flow = flow()
        let running = Task { await flow.run() }
        defer { running.cancel() }
        await settle()
        await camera.calibrate(leftWink: 0.15)
        guard case .calibrating(let model) = flow.stage else { Issue.record("\(flow.stage)"); return }
        #expect(model.state == .failed(.leftWeak))
        #expect(router.calibration == nil)
        model.start()
        await camera.calibrate()
        guard case .playing = flow.stage else { Issue.record("\(flow.stage)"); return }
    }

    @Test func calibrationHappensOncePerSession() async {
        router.calibration = Calibration(
            baseL: 0.1, baseR: 0.1, peakL: 0.7, peakR: 0.7, swapped: false, relaxedSmile: 0)
        let flow = flow()
        let running = Task { await flow.run() }
        defer { running.cancel() }
        await settle()
        guard case .playing = flow.stage else { Issue.record("\(flow.stage)"); return }
    }

    @Test func theFirstGameStartsWithPracticeAndTheNextDoesNot() async {
        saves.knowsWinking = false
        saves.knowsTouch = false
        let first = flow()
        let running = Task { await first.run() }
        await settle()
        await camera.calibrate()
        guard case .learning(let practice) = first.stage else { Issue.record("\(first.stage)"); return }
        await settle()
        for _ in 0..<(60 * 60) {
            guard case .learning = first.stage else { break }
            camera.time += 1.0 / 60
            var side: Side?
            if practice.board.songTime(at: camera.time) == practice.board.nextTile?.time { side = practice.nextLane }
            practice.receive(FaceSample(
                time: camera.time, blinkLeft: side == .left ? 0.85 : 0.1, blinkRight: side == .right ? 0.85 : 0.1,
                smile: 0, isTracked: true))
            practice.tick(now: camera.time)
        }
        guard case .playing = first.stage else { Issue.record("\(first.stage)"); return }
        #expect(saves.knowsWinking && !saves.knowsTouch)
        running.cancel()
        first.stop()

        let second = flow()
        let again = Task { await second.run() }
        defer { again.cancel() }
        await settle()
        guard case .playing = second.stage else { Issue.record("\(second.stage)"); return }
    }

    @Test func practiceCanBeSkipped() async {
        saves.knowsWinking = false
        let flow = flow()
        let running = Task { await flow.run() }
        defer { running.cancel() }
        await settle()
        await camera.calibrate()
        guard case .learning = flow.stage else { Issue.record("\(flow.stage)"); return }
        flow.finishLearning()
        guard case .playing = flow.stage else { Issue.record("\(flow.stage)"); return }
        #expect(saves.knowsWinking)
    }

    @Test func leavingStopsTheCamera() async {
        let flow = flow()
        let running = Task { await flow.run() }
        await settle()
        #expect(camera.isRunning)
        running.cancel()
        flow.stop()
        #expect(!camera.isRunning)
    }
}

/// Draws the camera screens, which the simulator cannot reach by itself.
@MainActor
@Suite struct CameraScreenPictures {
    @Test func drawCalibrationScreens() throws {
        let running = CalibrationModel(onStep: {}, onDone: { _ in })
        for frame in 0..<200 {
            running.receive(FaceSample(time: Double(frame) / 60, blinkLeft: 0.1, blinkRight: 0.1, smile: 0, isTracked: true))
        }
        let failed = CalibrationModel(onStep: {}, onDone: { _ in })
        for frame in 0..<500 {
            failed.receive(FaceSample(time: Double(frame) / 60, blinkLeft: 0.1, blinkRight: 0.1, smile: 0, isTracked: true))
        }
        #expect(failed.state == .failed(.leftWeak))
        for (name, model) in [("calibration-running", running), ("calibration-failed", failed)] {
            try save(name, CalibrationView(model: model, onTouch: {}, onExit: {}) { Color.deepRed })
        }
        try save("camera-off", NoCameraView(
            title: "The camera is off",
            detail: "Allow the camera in Settings to play by winking. Your face data stays on your iPhone.",
            offersSettings: true, onTouch: {}, onExit: {}))
    }

    private func save(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.frame(width: 390, height: 780))
        let image = try #require(renderer.uiImage)
        Attachment.record(try #require(image.pngData()), named: "\(name).png")
        try image.pngData()?.write(to: URL.temporaryDirectory.appending(path: "\(name).png"))
    }
}
