import Foundation
import Observation

/// Which screen is showing, plus what the app remembers until it closes.
@MainActor
@Observable
final class AppRouter {
    enum Screen { case rhythmMenu, rhythm(Song, Level, round: Int) }

    private(set) var screen = Screen.rhythmMenu
    private var rounds = 0

    /// Set when the player chooses touch over the camera.
    var prefersTouch = false
    /// What calibration learned. Kept in memory only, until the app closes.
    var calibration: Calibration?
    var cameraDelay = Scoring.defaultDelay
    /// Touches have no camera delay, so this correction starts at zero.
    var touchDelay: TimeInterval = 0

    @ObservationIgnored let saves: any SaveStore
    @ObservationIgnored let piano = PianoEngine()
    @ObservationIgnored let haptics = Haptics()
    @ObservationIgnored private lazy var faceInput = ARFaceInput()

    init(saves: (any SaveStore)? = nil) { self.saves = saves ?? DefaultsStore() }

    /// The simulator has no face tracking, and UI tests pass `-useTouch`.
    static let mustUseTouch: Bool = {
        #if targetEnvironment(simulator)
        true
        #else
        ProcessInfo.processInfo.arguments.contains("-useTouch")
        #endif
    }()

    var usesTouch: Bool { Self.mustUseTouch || prefersTouch }

    /// Nil when this iPhone has no face tracking.
    func makeInput() -> (any FaceInput)? {
        if usesTouch { return TouchFaceInput() }
        return ARFaceInput.isSupported ? faceInput : nil
    }

    func play(_ song: Song, _ level: Level) {
        rounds += 1
        screen = .rhythm(song, level, round: rounds)
    }

    func showMenu() { screen = .rhythmMenu }
}
