import AVFoundation
import Observation

/// One visit to the Rhythm game: camera checks, calibration and practice when needed, the round, the results.
@MainActor
@Observable
final class RhythmFlow {
    enum Stage {
        case starting, unsupported, cameraDenied
        case calibrating(CalibrationModel)
        case learning(TutorialModel)
        case playing(RhythmGameModel)
        case results(RoundResult)
    }

    let song: Song
    let level: Level
    private(set) var stage = Stage.starting
    private(set) var input: (any FaceInput)?
    private let router: AppRouter
    private let usesTouch: Bool
    private let makeInput: () -> (any FaceInput)?
    private let askForCamera: () async -> Bool
    private let sound: any SoundPlaying
    private let lastNote: Duration

    init(
        song: Song, level: Level, router: AppRouter, sound: (any SoundPlaying)? = nil,
        lastNote: Duration = .seconds(1.2), usesTouch: Bool? = nil,
        askForCamera: @escaping () async -> Bool = RhythmFlow.systemCameraPermission,
        makeInput: (() -> (any FaceInput)?)? = nil
    ) {
        self.song = song
        self.level = level
        self.router = router
        self.sound = sound ?? router.piano
        self.lastNote = lastNote
        self.askForCamera = askForCamera
        self.makeInput = makeInput ?? router.makeInput
        self.usesTouch = usesTouch ?? router.usesTouch
    }

    /// Runs until the screen goes away.
    func run() async {
        guard let input = makeInput() else { stage = .unsupported; return }
        if !usesTouch {
            guard await askForCamera() else { stage = .cameraDenied; return }
        }
        guard !Task.isCancelled else { return }
        let samples = input.samples
        do { try input.start() } catch { stage = .unsupported; return }
        self.input = input

        if usesTouch || router.calibration != nil {
            learnOrPlay()
        } else {
            await sound.prepare(notes: [])      // the calibration tick
            guard !Task.isCancelled else { return }
            calibrate()
        }
        for await sample in samples {
            switch stage {
            case .calibrating(let model): model.receive(sample)
            case .learning(let model): model.receive(sample)
            case .playing(let model): model.receive(sample)
            default: break
            }
        }
    }

    func stop() {
        if case .calibrating(let model) = stage { model.stop() }
        input?.stop()
        input = nil
    }

    private func calibrate() {
        let model = CalibrationModel(
            onStep: { [sound, router] in
                sound.tick(at: nil)
                router.haptics.hit()
            },
            onDone: { [weak self] calibration in
                self?.router.calibration = calibration
                self?.learnOrPlay()
            })
        if case .calibrating(let old) = stage { old.stop() }
        stage = .calibrating(model)
        model.start()
    }

    /// The first time, the song's opening tiles wait for the player. Touch and winking are learned apart.
    private func learnOrPlay() {
        if case .calibrating(let model) = stage { model.stop() }
        guard !(usesTouch ? router.saves.knowsTouch : router.saves.knowsWinking) else { play(); return }
        let model = TutorialModel(
            song: song, calibration: usesTouch ? nil : router.calibration, needsFace: !usesTouch,
            delay: usesTouch ? router.touchDelay : router.cameraDelay, sound: sound, haptics: router.haptics,
            onDone: { [weak self] in self?.finishLearning() })
        stage = .learning(model)
        Task { await model.load() }
    }

    /// Also called by the Skip button: nobody has to practise twice.
    func finishLearning() {
        guard case .learning = stage else { return }
        if usesTouch { router.saves.knowsTouch = true } else { router.saves.knowsWinking = true }
        play()
    }

    private func play() {
        let model = RhythmGameModel(
            song: song, level: level, calibration: usesTouch ? nil : router.calibration, needsFace: !usesTouch,
            delay: usesTouch ? router.touchDelay : router.cameraDelay, sound: sound, haptics: router.haptics)
        stage = .playing(model)
        let onOver: (RoundResult) -> Void = { [weak self] in self?.finish($0) }
        Task {
            await model.load(onOver: onOver)
            #if DEBUG
            if let touch = input as? TouchFaceInput { Autoplay.start(model: model, input: touch) }
            #endif
        }
    }

    private func finish(_ result: RoundResult) {
        if let delay = result.newDelay {
            if usesTouch { router.touchDelay = delay } else { router.cameraDelay = delay }
        }
        Task {
            try? await Task.sleep(for: lastNote)
            guard input != nil else { return }      // the player already left
            stage = .results(result)
            stop()
        }
    }

    nonisolated static func systemCameraPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }
}

#if DEBUG
/// Plays a song through the touch input when the app starts with `-autoplay`. Debug builds only.
enum Autoplay {
    @MainActor
    static func start(model: RhythmGameModel, input: TouchFaceInput) {
        guard ProcessInfo.processInfo.arguments.contains("-autoplay") else { return }
        Task { [weak model, weak input] in
            var played = -1
            while let model, let input, model.stage != .over {
                let now = CACurrentMediaTime()
                if let tile = model.engine.nextTile, tile.id != played, model.stage == .playing,
                   model.engine.songTime(at: now) >= tile.time {
                    played = tile.id
                    input.press(tile.lane, at: now)
                    input.release(tile.lane)
                }
                try? await Task.sleep(for: .milliseconds(4))
            }
        }
    }
}
#endif
