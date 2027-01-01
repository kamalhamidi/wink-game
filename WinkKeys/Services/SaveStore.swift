import Foundation

/// What the app remembers between launches. Never anything about the player's face.
@MainActor
protocol SaveStore: AnyObject {
    /// True once the player has finished or skipped the practice for that way of playing.
    var knowsTouch: Bool { get set }
    var knowsWinking: Bool { get set }
}

@MainActor
final class DefaultsStore: SaveStore {
    private let defaults = UserDefaults.standard

    var knowsTouch: Bool {
        get { defaults.bool(forKey: "knowsTouch") }
        set { defaults.set(newValue, forKey: "knowsTouch") }
    }

    var knowsWinking: Bool {
        get { defaults.bool(forKey: "knowsWinking") }
        set { defaults.set(newValue, forKey: "knowsWinking") }
    }
}
