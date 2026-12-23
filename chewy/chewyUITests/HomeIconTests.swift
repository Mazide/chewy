import XCTest

/// The icon on the Home Screen wears the look of Chewy. iOS tells about each new icon in a window of its own,
/// and that window is how the test knows that the icon has changed.
final class HomeIconTests: XCTestCase {
    @MainActor func testTheIconFollowsTheLook() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()

        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), label)
            button.tap()
        }
        func closeWindow(_ name: String) {
            let window = phone.alerts.firstMatch
            XCTAssertTrue(window.waitForExistence(timeout: 10), name)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
            window.buttons.firstMatch.tap()
            XCTAssertTrue(window.waitForNonExistence(timeout: 5), name)
        }
        let icon = app.buttons[say("Same look on the app icon")].firstMatch

        // Chewy is dressed, but the phone still has the main icon, as after an update or a move to a new phone.
        // “Done” alone sets it right.
        tap(say("Mirror"))
        tap(say("Skin tone") + ": " + word("Bronze"))
        tap(say("Done"))
        app.launchEnvironment["CHEWY_TEST_ICON"] = "1"
        app.launch()
        tap(say("Mirror"))
        XCTAssertTrue(icon.waitForExistence(timeout: 5))
        XCTAssertTrue(icon.isSelected)
        tap(say("Done"))
        closeWindow("The icon catches up")

        tap(say("Mirror"))
        tap(word("Hats"))
        tap(word("Knit hat"))
        tap(say("Done"))
        closeWindow("A new icon")

        // The clothes are not on the icon: nothing to tell about.
        tap(say("Mirror"))
        tap(word("Top"))
        tap(word("Sweater"))
        tap(say("Done"))
        XCTAssertFalse(phone.alerts.firstMatch.waitForExistence(timeout: 3))

        // The main icon comes back at once and stays, whatever Chewy wears.
        tap(say("Mirror"))
        icon.tap()
        tap(say("Done"))
        closeWindow("The main icon")
        tap(say("Mirror"))
        XCTAssertTrue(icon.waitForExistence(timeout: 5))
        XCTAssertFalse(icon.isSelected)
        tap(word("Hair"))
        tap(word("Curls"))
        tap(say("Done"))
        XCTAssertFalse(phone.alerts.firstMatch.waitForExistence(timeout: 3))
    }
}
