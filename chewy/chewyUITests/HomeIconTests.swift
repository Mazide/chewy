import XCTest

/// The icon on the Home Screen wears the look of Chewy. iOS tells about each new icon in a window of its own,
/// and that window is how the test knows that the icon has changed.
final class HomeIconTests: XCTestCase {
    @MainActor private func tap(_ label: String, in app: XCUIApplication) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), label)
        button.tap()
    }
    @MainActor private var window: XCUIElement {
        XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
    }
    @MainActor private func closeWindow(_ name: String) {
        XCTAssertTrue(window.waitForExistence(timeout: 10), name)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        window.buttons.firstMatch.tap()
        XCTAssertTrue(window.waitForNonExistence(timeout: 5), name)
    }
    /// The phone keeps the icon of the run before. A new camp, where Chewy is as he comes, brings the main one back.
    @MainActor private func startWithTheMainIcon() {
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_TEST_ICON": "1"]
        app.launch()
        tap(say("Mirror"), in: app)
        tap(say("Done"), in: app)
        if window.waitForExistence(timeout: 3) { closeWindow("The icon of the run before is gone") }
        app.terminate()
    }

    @MainActor func testTheIconFollowsTheLook() {
        continueAfterFailure = false
        startWithTheMainIcon()
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ label: String) { self.tap(label, in: app) }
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
        XCTAssertFalse(window.waitForExistence(timeout: 3))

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
        XCTAssertFalse(window.waitForExistence(timeout: 3))
    }

    /// Hats are also put on and taken off outside the Mirror: on the page of the finds and in the backpack.
    @MainActor func testTheIconFollowsEveryHat() {
        continueAfterFailure = false
        startWithTheMainIcon()
        let app = XCUIApplication.speaking()
        // Both walks are over. Chewy is dressed already, but the phone still has the main icon.
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_TEST_ICON": "1",
            "CHEWY_TEST_SAVE": """
            {"version":5,"meals":[],"rewards":[],"coins":0,"multiplierTenths":10,"days":[],"owned":["garden-base"],\
            "garden":"garden-base","mirror":{"skin":"bronze"},"exploration":{"progress":{},"dayPeaks":{},"origins":{},\
            "found":["quiet-shore","pine-trail"],"seen":["quiet-shore","pine-trail"]}}
            """,
        ]
        app.launch()
        func tap(_ label: String) { self.tap(label, in: app) }
        // The icon waits for the person: it never changes by itself.
        XCTAssertFalse(window.waitForExistence(timeout: 3))

        tap(say("Backpack"))
        tap(say("Finds"))
        tap(say("Try it on"))
        tap(say("Wear it"))
        closeWindow("The hat from the finds")
        tap(say("Take the hat off"))
        closeWindow("Without the hat")
        tap(say("Back"))
        tap(word("Shore bucket hat"))
        tap(say("Use it"))
        closeWindow("The hat from the backpack")
    }
}
