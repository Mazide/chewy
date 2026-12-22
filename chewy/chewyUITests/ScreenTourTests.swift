import XCTest

/// One walk through every screen of the app that keeps a picture of each, for reviews of the design.
/// It checks that each screen can be reached and speaks one language; what it must say is checked elsewhere.
final class ScreenTourTests: XCTestCase {
    @MainActor func testTourOfTheScreens() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        var number = 0
        func capture(_ name: String) {
            number += 1
            // A page takes a moment to arrive: the picture is of where it stops.
            Thread.sleep(forTimeInterval: 0.8)
            app.assertOneLanguage(name)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = String(format: "%02d %@", number, name)
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), name, file: file, line: line)
            button.tap()
        }
        func meal(_ title: String) -> XCUIElement {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        }

        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 8))
        capture("camp")
        tap(say("Open today’s food journal"))
        capture("today-empty")
        tap(say("Close the journal"))

        tap(say("Add a meal"))
        capture("camera")
        tap(say("Take a photo"))
        capture("entry-one-photo")
        tap(say("Portion: %@", say("Large").lowercased()))
        capture("entry-portion")
        tap(say("Portion: %@", say("Regular").lowercased()))
        tap(say("Another photo of this meal"))
        capture("camera-next-photo")
        tap(say("Take another photo"))
        capture("entry-two-photos")
        tap(say("Save and analyze"))
        capture("camp-waiting")

        tap(say("Open today’s food journal"))
        XCTAssertTrue(meal(word("Veggies with grains")).waitForExistence(timeout: 8))
        capture("today-waiting")
        meal(word("Veggies with grains")).tap()
        XCTAssertTrue(app.buttons[say("Edit")].waitForExistence(timeout: 12))
        capture("result")
        tap(say("About this result"))
        capture("result-details")
        if app.buttons[say("Close")].exists { tap(say("Close")) }
        tap(word("Campfire"))
        capture("result-words")
        tap(say("Show at camp · %@", word("Campfire")))
        capture("camp-piece")
        tap(say("Back to the result"))
        tap(say("Open the photo"))
        capture("album")
        tap(say("Back to the meal"))
        tap(say("Edit"))
        capture("correction")
        let notes = app.textFields[say("For example, yogurt sauce")]
        notes.tap()
        notes.typeText(say("dressing"))
        capture("correction-writing")
        tap(say("Back to the result"))
        tap(say("Leave"))
        tap(say("Back to camp"))
        capture("camp-after-meal")

        // A second dish, from the gallery, so that the day has two entries.
        tap(say("Add a meal"))
        tap(say("Photo library"))
        capture("gallery")
        tap(say("Choose a photo: %@", word("Breakfast")))
        tap(say("Add photos · %lld", 1))
        tap(say("Save and analyze"))
        tap(say("Open today’s food journal"))
        XCTAssertTrue(meal(word("Oatmeal with berries")).waitForExistence(timeout: 8))
        // The demo analysis answers in two seconds.
        XCTAssertTrue(
            app.buttons.containing(
                NSPredicate(
                    format: "label CONTAINS %@ AND label CONTAINS %@", word("Oatmeal with berries"),
                    say("Result is ready"))
            )
            .firstMatch.waitForExistence(timeout: 12))
        capture("today-two-meals")
        tap(say("Close the journal"))

        tap(say("Backpack"))
        capture("backpack")
        tap(say("Shop"))
        capture("shop")
        tap(say("Scenery"))
        tap(say("Quiet Lake"))
        capture("shop-backdrops")
        tap(say("See it at camp"))
        capture("shop-look")
        tap(say("Back to the backpack"))
        tap(say("Back to camp"))
        tap(say("Journey"))
        capture("path")
        tap(say("Back to camp"))
        tap(say("Mirror"))
        capture("mirror")
        tap(say("Cancel"))

        // The walks nearby open when something tells how much the person moves.
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = "0"
        app.launch()
        tap(say("Backpack"))
        tap(say("Finds"))
        capture("findings")
        tap(say("Back"))
        tap(say("Back to camp"))
        tap(say("Journey"))
        capture("path-nearby")
        tap(say("Explore nearby"))
        capture("vicinity")
        app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", say("Quiet Shore"))).firstMatch.tap()
        capture("vicinity-chosen")

        // A walk that reached its end needs a launch with the activity of the day.
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = "2000"
        app.launch()
        let discovery = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("See the finds")))
            .firstMatch
        XCTAssertTrue(discovery.waitForExistence(timeout: 8))
        capture("camp-finding")
        discovery.tap()
        capture("finding")
        tap(say("Try it on"))
        capture("finding-tried")
        tap(say("Wear it"))
        capture("finding-worn")
        tap(say("Back to the area"))
        capture("vicinity-found")

        // The introduction shows again at a launch that asks for it.
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = nil
        app.launchEnvironment["CHEWY_STORY_INTRO"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 8))
        capture("intro-welcome")
        tap(say("Try an example"))
        XCTAssertTrue(app.staticTexts[say("Tap the chickpeas")].waitForExistence(timeout: 8))
        capture("intro-example")
        tap(say("Chickpeas"))
        capture("intro-chickpeas")
        tap(say("Go to my camp"))
        // This camp already has meals of today, so there is no invitation; the page of today has what is left.
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("Want a photo reminder?")].waitForExistence(timeout: 8))
        capture("today-first-days")
        tap(say("How food changes the camp"))
        capture("today-how-food-changes")
        app.swipeUp()
        capture("today-how-food-changes-lower")
        if !app.buttons[say("Set it up")].isHittable { app.swipeUp() }
        tap(say("Set it up"))
        capture("reminder-time")

        // A new camp invites to the first meal, and explains the first new day.
        app.terminate()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_INTRO": "1"]
        app.launch()
        tap(say("Go straight to camp"))
        XCTAssertTrue(app.staticTexts[say("This is your camp")].waitForExistence(timeout: 8))
        capture("camp-invitation")

        // A meal nobody sent waits on the next day: the same wall-clock time on adjacent dates.
        let hourUTC = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: .now).hour!
        let zones =
            (9...10).contains(hourUTC)
            ? ("Etc/GMT+12", "Etc/GMT-12") : ("Pacific/Honolulu", "Pacific/Kiritimati")
        app.terminate()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_INTRO": "1", "TZ": zones.0]
        app.launch()
        tap(say("Go straight to camp"))
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        XCTAssertTrue(app.buttons[say("Save and analyze")].waitForExistence(timeout: 8))
        app.terminate()
        app.launchEnvironment["TZ"] = zones.1
        app.launchEnvironment["CHEWY_STORY_INTRO"] = nil
        app.launch()
        XCTAssertTrue(app.staticTexts[say("A new day at camp")].waitForExistence(timeout: 8))
        capture("camp-new-day")
        tap(say("Got it"))
        tap(say("Add a meal"))
        capture("leftover")
        tap(say("Remove the photos"))
        capture("leftover-remove")
        app.alerts.buttons[say("Remove")].tap()
        XCTAssertTrue(app.buttons[say("Take a photo")].waitForExistence(timeout: 8))

        // The photos may leave the phone only with the person's word.
        app.terminate()
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_ANALYSIS_SERVER": "http://127.0.0.1:9",
            "CHEWY_ANALYSIS_PARTNER": "gemini", "CHEWY_TEST_USAGE": "1", "CHEWY_STORY_INTRO": "1",
        ]
        app.launch()
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 8))
        capture("intro-counts")
        tap(say("Go straight to camp"))
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        XCTAssertTrue(app.buttons[say("I agree")].waitForExistence(timeout: 8))
        capture("consent")
        app.swipeUp()
        capture("consent-lower")
        tap(say("Not now"))
        capture("camp-needs-consent")
        meal(say("Waiting for your OK")).tap()
        capture("record-needs-consent")
        tap(say("See what’s sent"))
        tap(say("I agree"))
        XCTAssertTrue(app.staticTexts[say("No connection")].waitForExistence(timeout: 12))
        capture("record-offline")
        tap(say("Back to camp"))
        tap(say("Time of day and privacy"))
        capture("camp-menu")
        tap(say("Privacy"))
        XCTAssertTrue(app.staticTexts[say("Your photos and privacy")].waitForExistence(timeout: 8))
        capture("privacy")
        app.swipeUp()
        capture("privacy-lower")
        tap(say("Stop sending photos"))
        capture("privacy-stop")
        app.alerts.buttons[say("Cancel")].tap()

        // The same question when nobody but the server sees the photos, and an entry over the limit of the day.
        app.terminate()
        let now = Date.now.timeIntervalSinceReferenceDate, zone = TimeZone.current.identifier
        let day = Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_ANALYSIS_SERVER": "http://127.0.0.1:9",
            "CHEWY_ANALYSIS_PARTNER": "none",
            "CHEWY_TEST_SAVE": """
            {"version":5,"rewards":[],"coins":11,"multiplierTenths":10,"days":["\(day)"],"owned":["garden-base"],\
            "garden":"garden-base","mirror":{},"consent":{"version":1,"date":\(now)},"meals":[{"id":"\(UUID())",\
            "firstPhotoAt":\(now),"day":"\(day)","timeZone":"\(zone)","pending":{"id":"\(UUID())","createdAt":\(now),\
            "attempt":1,"state":{"postponed":{"until":\(now + 86400)}},"input":{"name":"","notes":"",\
            "portion":"regular","photos":[{"id":"\(UUID())","demoKey":"meal"}]}}}]}
            """,
        ]
        app.launch()
        XCTAssertTrue(meal(say("Goes out tomorrow")).waitForExistence(timeout: 8))
        capture("camp-tomorrow")
        meal(say("Goes out tomorrow")).tap()
        XCTAssertTrue(app.staticTexts[say("That’s all the analyses for today")].waitForExistence(timeout: 8))
        capture("record-tomorrow")
        tap(say("Back to camp"))
        tap(say("Time of day and privacy"))
        tap(say("Privacy"))
        capture("privacy-own-server")

        // A saved camp nobody can read.
        app.terminate()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_TEST_SAVE": "{"]
        app.launch()
        XCTAssertTrue(app.staticTexts[say("The camp won’t open")].waitForExistence(timeout: 8))
        capture("trouble")
        tap(say("Start a new camp"))
        capture("trouble-new-camp")
    }

    /// The pages of a meal with what a real analysis may say: a long name, many products, long questions.
    /// Needs a server at the given address that answers so:
    /// `TEST_RUNNER_CHEWY_TOUR_SERVER=http://127.0.0.1:8799 xcodebuild test …`
    @MainActor func testPagesOfALongAnswer() throws {
        guard let server = ProcessInfo.processInfo.environment["CHEWY_TOUR_SERVER"] else {
            throw XCTSkip("needs CHEWY_TOUR_SERVER")
        }
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_ANALYSIS_SERVER": server]
        app.launch()
        var number = 0
        func capture(_ name: String) {
            number += 1
            Thread.sleep(forTimeInterval: 0.8)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = String(format: "%02d %@", number, name)
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), name, file: file, line: line)
            button.tap()
        }
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        tap(say("I agree"))
        tap(say("Open today’s food journal"))
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Result is ready"))).firstMatch
        // A model on this computer answers in seconds, but its first answer waits until it is loaded.
        XCTAssertTrue(ready.waitForExistence(timeout: 60))
        capture("long-today")
        ready.tap()
        XCTAssertTrue(app.buttons[say("About this result")].waitForExistence(timeout: 8))
        capture("long-result")
        app.swipeUp()
        capture("long-result-lower")
        tap(say("About this result"))
        capture("long-result-words")
    }
}
