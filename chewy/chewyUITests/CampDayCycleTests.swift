import XCTest

final class CampDayCycleTests: XCTestCase {
    @MainActor func testTwoMealsBecomeHistoryOnTheNextLocalDay() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        // These zones have the same wall-clock time on adjacent dates. Only the
        // app under test sees the override. Keep the fixture clear of midnight.
        let hourUTC = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: .now).hour!
        let zones =
            (9...10).contains(hourUTC)
            ? ("Etc/GMT+12", "Etc/GMT-12") : ("Pacific/Honolulu", "Pacific/Kiritimati")
        app.launchEnvironment["TZ"] = zones.0
        app.launchEnvironment["CHEWY_STORY_HOUR"] = "12"
        app.launch()

        func tap(_ name: String) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), name)
            button.tap()
        }
        func row(_ text: String) -> XCUIElement {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        }
        /// What a drawn piece says about itself: its stage and the products that fed it.
        func piece(_ name: String) -> String { app.buttons[name].firstMatch.value as? String ?? "" }
        func capture(_ title: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = title
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let firstMeal = word("Veggies with grains")
        let secondMeal = word("Oatmeal with berries")
        let balance = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", say("%lld coins", 22))).firstMatch

        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 6))
        capture("01 The camp before the meal")
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        row(firstMeal).tap()
        XCTAssertTrue(app.buttons[word("Tent")].waitForExistence(timeout: 8))
        XCTAssertTrue(piece(word("Tent")).contains(word("Doorway up")))
        XCTAssertTrue(piece(word("Daisies")).contains(word("Buds")))
        XCTAssertTrue(piece(word("Campfire")).contains(word("First flames")), "chickpeas feed the fire too")
        tap(say("Back to camp"))
        XCTAssertTrue(app.staticTexts[word("Leaves") + " → " + word("Buds")].waitForExistence(timeout: 5))
        capture("02 The tent, the fire and the daisies after the first photo")

        tap(say("Add a meal"))
        tap(say("Photo library"))
        tap(say("Choose a photo: %@", word("Breakfast")))
        tap(say("Add photos · %lld", 1))
        tap(say("Save and analyze"))
        row(secondMeal).tap()
        XCTAssertTrue(app.buttons[word("Daisies")].waitForExistence(timeout: 8))
        XCTAssertTrue(piece(word("Daisies")).contains(word("Flowers")))
        tap(say("Back to camp"))
        XCTAssertTrue(app.staticTexts[word("Buds") + " → " + word("Flowers")].waitForExistence(timeout: 5))
        capture("03 The daisies after the second meal")
        XCTAssertTrue(balance.exists)

        app.terminate()
        app.launchEnvironment["TZ"] = zones.1
        app.launch()
        XCTAssertTrue(balance.waitForExistence(timeout: 6))
        capture("04 The same stop on a new day")
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("No meals yet today")].waitForExistence(timeout: 6))
        XCTAssertFalse(row(firstMeal).exists)
        XCTAssertFalse(row(secondMeal).exists)
        XCTAssertTrue(app.staticTexts[say("Past meals")].exists)
        let previousDay = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", say("Day · %@", "")))
            .firstMatch
        previousDay.tap()
        XCTAssertTrue(app.staticTexts[say("A day at camp")].waitForExistence(timeout: 6))
        XCTAssertTrue(row(firstMeal).exists)
        XCTAssertTrue(row(secondMeal).exists)
        // The pieces of that day, as its meals left them.
        XCTAssertTrue(piece(word("Fruits and veggies")).contains(word("Flowers")))
        capture("05 The meals and the pieces of yesterday")
        row(secondMeal).tap()
        XCTAssertTrue(app.buttons[word("Daisies")].waitForExistence(timeout: 6))
        XCTAssertTrue(piece(word("Daisies")).contains(word("Flowers")))
        // A past day has nothing to show in the camp of today.
        tap(word("Campfire"))
        XCTAssertTrue(
            app.staticTexts[word("Campfire") + " · " + word("Carbs").lowercased()].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons[say("Show at camp · %@", word("Campfire"))].exists)
        tap(say("Back to the day"))
        XCTAssertTrue(row(firstMeal).exists)
    }
}
