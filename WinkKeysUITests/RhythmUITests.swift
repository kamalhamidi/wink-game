import XCTest

@MainActor
final class RhythmFinishUITests: XCTestCase {
    /// A whole song, played in real time through the touch input.
    func testASongCanBeFinished() {
        let app = XCUIApplication()
        app.launchArguments = ["-knowsTouch", "YES", "-useTouch", "-autoplay"]
        app.launch()
        app.buttons["level-fast"].tap()
        app.buttons["song-ode"].tap()
        XCTAssertTrue(app.staticTexts["finished"].waitForExistence(timeout: 60))
        XCTAssertEqual(app.staticTexts["accuracy"].label.filter(\.isNumber), "100")
        XCTAssertEqual(app.staticTexts["longestStreak"].label, "28")
        XCTAssertEqual(app.staticTexts["extraWinks"].label, "0")
    }
}

@MainActor
final class RhythmLoseUITests: XCTestCase {
    func testASongCanBeLostAndLeft() {
        let app = XCUIApplication()
        app.launchArguments = ["-knowsTouch", "YES", "-useTouch"]
        app.launch()
        app.buttons["level-fast"].tap()
        app.buttons["song-twinkle"].tap()
        XCTAssertTrue(app.staticTexts["failed"].waitForExistence(timeout: 30))
        XCTAssertEqual(app.staticTexts["resultScore"].label, "Score 0")
        app.buttons["Play again"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["exit"].exists)
        app.buttons["pause"].tap()
        XCTAssertTrue(app.buttons["exit"].waitForExistence(timeout: 5))
        app.buttons["exit"].tap()
        XCTAssertTrue(app.buttons["song-twinkle"].waitForExistence(timeout: 5))
    }
}

@MainActor
final class RhythmTouchUITests: XCTestCase {
    /// Real finger taps reach the game, and leaving the app pauses it.
    func testTapsScoreAndBackgroundingPauses() {
        let app = XCUIApplication()
        app.launchArguments = ["-knowsTouch", "YES", "-useTouch"]
        app.launch()
        app.buttons["song-twinkle"].tap()
        let pad = app.descendants(matching: .any)["touchPad"]
        XCTAssertTrue(pad.waitForExistence(timeout: 10), app.debugDescription)
        let left = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.6))
        // The first two tiles are on the left, at 3.2 and 4.4 s. Early taps are harmless.
        let deadline = Date().addingTimeInterval(7)
        while app.staticTexts["score"].label == "0", Date() < deadline { left.tap() }
        XCTAssertNotEqual(app.staticTexts["score"].label, "0")

        app.buttons["pause"].tap()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
        app.buttons["resume"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
        app.buttons["resume"].tap()
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
    }
}

@MainActor
final class TutorialUITests: XCTestCase {
    /// A first-time player follows the instructions with real taps, then the real song starts.
    func testAFirstGameTeachesThenPlays() {
        let app = XCUIApplication()
        app.launchArguments = ["-knowsTouch", "NO", "-useTouch"]
        app.launch()
        app.buttons["song-twinkle"].tap()
        let pad = app.descendants(matching: .any)["touchPad"]
        func says(_ text: String) -> Bool {
            app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch.waitForExistence(timeout: 10)
        }
        XCTAssertTrue(app.buttons["skip"].waitForExistence(timeout: 10))
        for (index, side) in ["LEFT", "LEFT", "RIGHT", "RIGHT"].enumerated() {
            XCTAssertTrue(says("Tap the \(side) side"), "tile \(index)")
            if index == 0 {
                pad.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.6)).tap()     // the wrong side
                sleep(1)        // the answer "Try the other side" comes first
                XCTAssertTrue(says("Tap the \(side) side"))
            }
            pad.coordinate(withNormalizedOffset: CGVector(dx: side == "LEFT" ? 0.25 : 0.75, dy: 0.6)).tap()
        }
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["score"].label, "0")
    }
}
