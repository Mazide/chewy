import XCTest

/// The way of somebody new through a Release build, as it is: the introduction, two photos of their own from the
/// system gallery, the consent, the answers of a real server, a changed camp, the reminder, and the consent
/// taken back. Nothing is prepared inside the app, so it needs a simulator that has never had it, with at least
/// two photos of food, and a running analysis server. The scheme `chewy-release` runs it, see AGENTS.md.
final class ReleaseWalkTests: XCTestCase {
    private let app = XCUIApplication()
    private var number = 0

    @MainActor func testSomebodyNewSeesTheCampChange() throws {
        guard ProcessInfo.processInfo.environment["CHEWY_RELEASE_WALK"] == "1" else {
            throw XCTSkip("runs in the scheme chewy-release")
        }
        continueAfterFailure = false
        app.launch()

        // The introduction.
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 30))
        capture("welcome")
        tap(say("Try an example"))
        XCTAssertTrue(app.staticTexts[say("Tap the chickpeas")].waitForExistence(timeout: 10))
        capture("example")
        tap(say("Chickpeas"))
        XCTAssertTrue(app.staticTexts[say("Chickpeas and the tent")].waitForExistence(timeout: 10))
        capture("example-chickpeas")
        tap(say("Go to my camp"))
        XCTAssertTrue(app.staticTexts[say("This is your camp")].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons[say("%lld coins", 0)].exists)
        capture("camp-empty")

        // The first meal. The card of the invitation has the button too.
        tap(say("Add a meal"))
        XCTAssertTrue(app.staticTexts[say("The camera isn’t available")].waitForExistence(timeout: 10))
        capture("no-camera")
        tap(say("Choose from your photos"))
        choosePhoto(0, picture: "system-gallery")
        XCTAssertTrue(app.buttons[say("Save and analyze")].waitForExistence(timeout: 20))
        capture("entry")
        tap(say("Save and analyze"))
        XCTAssertTrue(
            app.staticTexts[say("May Nom Diaries send your meal photos for analysis?")].waitForExistence(timeout: 10))
        capture("consent")
        app.swipeUp()
        capture("consent-lower")
        tap(say("I agree"))
        XCTAssertTrue(app.buttons[say("Open today’s food journal")].waitForExistence(timeout: 10))
        capture("camp-waiting")
        openResult(1)

        // The second one goes without a question.
        tap(say("Add a meal"))
        tap(say("Choose from your photos"))
        choosePhoto(1, picture: nil)
        tap(say("Save and analyze"))
        XCTAssertTrue(app.buttons[say("Open today’s food journal")].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts[say("May Nom Diaries send your meal photos for analysis?")].exists)
        openResult(2)

        // The reminder, with the question of the system.
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("Want a photo reminder?")].waitForExistence(timeout: 10))
        capture("today")
        tap(say("Set it up"))
        XCTAssertTrue(app.staticTexts[say("When would you like a reminder?")].waitForExistence(timeout: 10))
        capture("reminder-time")
        tap(say("Save"))
        let question = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 15))
        capture("reminder-permission", ofApp: false)
        question.buttons["Allow"].tap()
        let line = app.buttons[say("Photo reminder")]
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        XCTAssertNotEqual(line.value as? String, say("Off"))
        capture("today-reminder")
        tap(say("Close the journal"))

        // Everything else there is to open.
        tap(say("Backpack"))
        capture("backpack")
        tap(say("Shop"))
        capture("shop")
        tap(say("Back to camp"))
        tap(say("Journey"))
        capture("journey")
        tap(say("Back to camp"))
        tap(say("Mirror"))
        capture("mirror")
        tap(say("Cancel"))

        // The camp is the same after the app has been closed.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons[say("%lld coins", 22)].waitForExistence(timeout: 30))
        capture("camp-again")

        // The consent taken back.
        tap(say("Time of day and privacy"))
        capture("place-menu")
        tap(say("Privacy"))
        XCTAssertTrue(app.staticTexts[say("Your photos and privacy")].waitForExistence(timeout: 10))
        capture("privacy")
        tap(say("Stop sending photos"))
        let stop = app.alerts.buttons[say("Stop and delete")]
        XCTAssertTrue(stop.waitForExistence(timeout: 10))
        capture("privacy-stop")
        stop.tap()
        // The journal keeps what it had.
        tap(say("Open today’s food journal"))
        capture("today-after-stop")
        XCTAssertEqual(app.buttons.containing(newResult).count, 0, "both results have been seen")
    }

    /// A meal with an answer nobody has looked at. A model may leave some of the food open.
    private var newResult: NSPredicate {
        NSCompoundPredicate(
            orPredicateWithSubpredicates: ["Result is ready", "Partial result is ready", "Ready · needs details"].map {
                NSPredicate(format: "label CONTAINS %@", say($0))
            })
    }

    /// Waits for the answer of the server, looks at it and returns to the camp to see what has changed.
    @MainActor private func openResult(_ count: Int) {
        let ready = app.buttons.containing(newResult).firstMatch
        // A model on this computer answers in seconds, but its first answer waits until it is loaded.
        XCTAssertTrue(ready.waitForExistence(timeout: 240))
        capture("camp-ready-\(count)")
        ready.tap()
        XCTAssertTrue(app.buttons[say("About this result")].waitForExistence(timeout: 10))
        capture("result-\(count)")
        app.swipeUp()
        capture("result-\(count)-lower")
        tap(say("Back to camp"))
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 10))
        capture("camp-changed-\(count)")
    }

    /// The gallery belongs to the system: it runs apart from the app, over it.
    @MainActor private func choosePhoto(_ index: Int, picture: String?) {
        let photos = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'"))
        let found = photos.element(boundBy: index).waitForExistence(timeout: 30)
        if let picture { capture(picture, ofApp: false) }
        guard found else {
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "the gallery"
            tree.lifetime = .keepAlways
            add(tree)
            return XCTFail("the gallery shows no photos")
        }
        // Its elements take no taps of their own from here, only the screen does.
        func touch(_ element: XCUIElement) {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        touch(photos.element(boundBy: index))
        let done = app.buttons["Add"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        touch(done)
        XCTAssertTrue(done.waitForNonExistence(timeout: 15), "the gallery has closed")
    }

    @MainActor private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 15), name, file: file, line: line)
        button.tap()
    }

    /// Keeps a picture of the screen. What the app itself shows has to be in one language.
    @MainActor private func capture(_ name: String, ofApp: Bool = true) {
        number += 1
        // A page takes a moment to arrive: the picture is of where it stops.
        Thread.sleep(forTimeInterval: 1)
        if ofApp { app.assertOneLanguage(name) }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = String(format: "%02d %@", number, name)
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
