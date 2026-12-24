import XCTest

final class FinishedStoryTests: XCTestCase {
    // Compare rendered pixels at a fixed resolution. PNG encoding and edge
    // antialiasing may differ slightly after the navigation zoom.
    @MainActor private func portraitPixels(_ element: XCUIElement) -> [UInt8] {
        let width = 80
        let height = 160
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let image = element.screenshot().image.cgImage!
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return bytes
    }

    /// What a piece of the camp says about the meal on its result:
    /// “Leaves → Buds. strawberries, blueberries · fruits and veggies”.
    @MainActor private func piece(_ app: XCUIApplication, _ name: String) -> String {
        app.buttons[name].firstMatch.value as? String ?? ""
    }

    private func assertSamePortrait(_ lhs: [UInt8], _ rhs: [UInt8], file: StaticString = #filePath, line: UInt = #line)
    {
        let delta = zip(lhs, rhs).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        XCTAssertLessThan(Double(delta) / Double(lhs.count), 0.5, file: file, line: line)
    }

    @MainActor func testMirrorLayersPreviewCancelAndPersist() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()

        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), label)
            button.tap()
        }
        func reflection() -> [UInt8] {
            let hero = app.descendants(matching: .any)["mirror-reflection"].firstMatch
            XCTAssertTrue(hero.waitForExistence(timeout: 5))
            return portraitPixels(hero)
        }
        func capture(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }

        tap(say("Mirror"))
        capture("Body")
        func select(_ category: String, _ item: String) {
            tap(category)
            let before = reflection()
            let button = app.buttons[item].firstMatch
            for _ in 0..<3 where !button.isHittable { app.scrollViews.firstMatch.swipeUp() }
            tap(item)
            XCTAssertTrue(button.isSelected, item)
            XCTAssertFalse(before == reflection(), item)
        }
        select(word("Body"), word("Feminine"))
        select(word("Body"), say("Skin tone") + ": " + word("Bronze"))
        select(word("Face"), word("Freckles"))
        select(word("Face"), word("Mustache"))
        select(word("Hair"), word("Curls"))
        select(word("Hats"), word("Knit hat"))
        XCTAssertFalse(app.buttons[word("Shore bucket hat")].exists)
        tap(word("Hair"))
        let hatted = reflection()
        app.switches[say("Show the hat")].tap()
        XCTAssertFalse(hatted == reflection())
        select(word("Glasses"), word("Monocle"))
        capture("Glasses")
        select(word("Top"), word("Lava jacket"))
        select(word("Pants"), word("Cargo pants"))
        select(word("Pants"), say("Pants color") + ": " + word("Moss"))
        select(word("Shoes"), word("Frog boots"))
        let dressed = reflection()
        capture("Shoes")
        tap(say("Done"))
        capture("The look at camp")
        app.terminate()
        app.launch()
        tap(say("Mirror"))
        XCTAssertTrue(app.buttons[word("Feminine")].isSelected)
        assertSamePortrait(reflection(), dressed)
        select(word("Top"), word("Frog raincoat"))
        tap(say("Cancel"))
        tap(say("Mirror"))
        assertSamePortrait(reflection(), dressed)
        tap(word("Hair"))
        XCTAssertTrue(app.buttons[word("Curls")].isSelected)
        tap(word("Body"))
        tap(word("Masculine"))
        tap(say("Back to camp"))
        tap(say("Mirror"))
        XCTAssertTrue(app.buttons[word("Feminine")].isSelected)
    }

    @MainActor func testMirrorCombinesOwnedOutfitAndProp() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), label)
            button.tap()
        }
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        tap(say("Backpack"))
        for (category, item) in [(say("Outfits"), say("Trail outfit")), (say("Props"), say("Marshmallow stick"))] {
            tap(say("Shop"))
            tap(category)
            app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch.tap()
            tap(say("Buy · %@", say("%lld coins", 5)))
            tap(say("Buy for %@", say("%lld coins", 5)))
        }
        tap(say("Back to camp"))
        tap(say("Mirror"))
        tap(word("Top"))
        let hero = app.images["mirror-reflection"]
        let plain = portraitPixels(hero)
        tap(say("Trail jacket"))
        let trail = portraitPixels(hero)
        XCTAssertFalse(trail == plain)
        let prop = app.switches[say("Marshmallow stick")]
        if !prop.isHittable { app.scrollViews.firstMatch.swipeUp() }
        prop.tap()
        let equipped = portraitPixels(hero)
        XCTAssertFalse(equipped == trail)
        tap(say("Done"))
        tap(say("Mirror"))
        assertSamePortrait(portraitPixels(hero), equipped)
    }

    @MainActor func testMealSurvivesRelaunchAndChangesCamp() throws {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        // Keep the pending revision available while navigating back to cancel it.
        app.launchEnvironment["CHEWY_TEST_SLOW_ANALYSIS"] = "1"
        app.launch()
        func tap(_ name: String) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), name)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture("Camp")
        tap(say("Open today’s food journal"))
        tap(say("Add a meal"))
        capture("Camera")
        tap(say("Photo library"))
        capture("Gallery")
        tap(say("Choose a photo: %@", word("Breakfast")))
        tap(say("Add photos · %lld", 1))
        XCTAssertTrue(app.staticTexts[say("+%@ for this meal", say("%lld coins", 11))].waitForExistence(timeout: 5))
        tap(say("Another photo of this meal"))
        tap(say("Take another photo"))
        capture("Two photos")
        tap(say("Save and analyze"))
        let meal = app.buttons.containing(
            NSPredicate(
                format: "label CONTAINS %@ AND label CONTAINS %@", word("Oatmeal with berries"), say("%lld photos", 2))
        ).firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap(say("Open today’s food journal"))
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        meal.tap()
        // The result has come when the words behind its drawings can be opened.
        let result = app.buttons[say("About this result")]
        XCTAssertTrue(result.waitForExistence(timeout: 28))
        XCTAssertTrue(piece(app, word("Campfire")).contains(word("oatmeal")))
        XCTAssertTrue(piece(app, word("Daisies")).contains(word("strawberries") + ", " + word("blueberries")))
        XCTAssertFalse(app.buttons[word("Tent")].exists, "a piece the meal did not feed stays off the page")
        capture("Result")
        tap(say("Open the photo"))
        // The small prints of the album say which photo is open and how many there are.
        XCTAssertTrue(app.buttons[say("Photo %lld", 1)].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[say("Photo %lld", 1)].isSelected)
        XCTAssertFalse(app.buttons[say("Photo %lld", 3)].exists)
        tap(say("Photo %lld", 2))
        XCTAssertTrue(app.buttons[say("Photo %lld", 2)].isSelected)
        tap(say("Back to the meal"))
        // A tap on a piece spells its link to the meal out and offers to show the piece in the camp.
        tap(word("Campfire"))
        XCTAssertTrue(
            app.staticTexts[word("Campfire") + " · " + word("Carbs").lowercased()].waitForExistence(timeout: 4))
        capture("Result with the words of a piece")
        tap(say("Show at camp · %@", word("Campfire")))
        tap(say("Back to the result"))
        tap(say("Edit"))
        tap(say("Send the update"))
        tap(say("Open the previous result"))
        XCTAssertTrue(app.staticTexts[say("Previous result · an update is on its way")].waitForExistence(timeout: 4))
        XCTAssertTrue(piece(app, word("Campfire")).contains(word("oatmeal")))
        tap(say("Back to the update"))
        app.buttons[say("Meal details")].tap()
        tap(say("Cancel the update"))
        tap(say("Yes, cancel"))
        XCTAssertTrue(result.waitForExistence(timeout: 6))
        tap(say("Back to camp"))
        tap(say("Backpack"))
        tap(say("Shop"))
        XCTAssertTrue(
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", word("Flowers"))).firstMatch.exists)
        tap(say("Buy · %@", say("%lld coins", 5)))
        tap(say("Buy for %@", say("%lld coins", 5)))
        // The camp behind the backpack already wears the flowers: the look is applied from the sheet.
        tap(say("Use it"))
        XCTAssertTrue(app.staticTexts[say("In your camp now.")].exists)
        tap(say("Back to camp"))
        tap(say("Mirror"))
        tap(word("Hair"))
        tap(word("Curls"))
        tap(say("Done"))
        tap(say("Mirror"))
        tap(word("Hair"))
        XCTAssertTrue(
            app.buttons[word("Curls")].isSelected)
        tap(say("Cancel"))
        // Nothing tells how much the person moves, so the walks nearby are not offered, and neither are their finds.
        tap(say("Journey"))
        XCTAssertTrue(app.staticTexts[say("You are here")].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons[say("Explore nearby")].exists)
        tap(say("Back to camp"))
        tap(say("Backpack"))
        XCTAssertTrue(app.buttons[say("Shop")].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons[say("Finds")].exists)
        tap(say("Shop"))
        XCTAssertFalse(app.buttons[say("Hats")].exists, "a hat that is found is not for sale")
        tap(say("Back to camp"))
    }

    @MainActor func testShopSceneryAndLocalTime() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ name: String) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), name)
            button.tap()
        }
        func saveShot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        tap(say("Time of day"))
        tap(say("Night"))
        XCTAssertEqual(app.buttons[say("Time of day")].value as? String, say("Night"))
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        tap(say("Backpack"))
        tap(say("Shop"))
        // The supplies fill one of five looks; a light only decorates the camp, and it starts without one.
        tap(say("Supplies"))
        let shelf = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", word("Branch shelf"))).firstMatch
        XCTAssertTrue(shelf.waitForExistence(timeout: 6))
        saveShot("Supplies")
        tap(say("Lights"))
        let lantern = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", word("Oil lantern"))).firstMatch
        XCTAssertTrue(lantern.waitForExistence(timeout: 6))
        XCTAssertTrue(
            app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", say("No light"))).firstMatch.exists)
        saveShot("Lights")
        tap(say("Scenery"))
        let lake = app.buttons.containing(
            NSPredicate(
                format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", say("Quiet Lake"), say("%@ · trail", ""))
        ).firstMatch
        XCTAssertTrue(lake.waitForExistence(timeout: 6))
        lake.tap()
        saveShot("Backdrops")
        tap(say("See it at camp"))
        saveShot("A look at the lake by night")
        tap(say("Buy · %@", say("%lld coins", 5)))
        tap(say("Buy for %@", say("%lld coins", 5)))
        tap(say("Use it"))
        XCTAssertTrue(app.staticTexts[say("In your camp now.")].exists)
        tap(say("Back to camp"))
        app.terminate()
        app.launch()
        XCTAssertEqual(app.buttons[say("Time of day")].value as? String, say("Night"))
        saveShot("The bought lake after a relaunch")
        tap(say("Time of day"))
        tap(say("Auto"))
        tap(say("Mirror"))
        tap(say("Done"))
        tap(say("Backpack"))
        tap(say("Scenery"))
        XCTAssertTrue(app.staticTexts[say("In your camp now.")].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts[say("Quiet Lake")].firstMatch.exists)
        // A trail shows the first stop of its place, as the camp draws it.
        tap(say("Shop"))
        let trail = app.buttons.containing(
            NSPredicate(format: "label BEGINSWITH %@", say("%@ · trail", word("Mushroom Forest")))
        ).firstMatch
        for _ in 0..<4 where !trail.isHittable { app.swipeUp() }
        XCTAssertTrue(trail.isHittable)
        saveShot("Trails")
    }

    @MainActor func testGalleryOnlyOfflineRetryAndDelete() throws {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString,
            "CHEWY_STORY_CAMERA": "denied",
            "CHEWY_STORY_OUTCOME": "offline",
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        tap(say("Add a meal"))
        XCTAssertTrue(app.staticTexts[say("The camera isn’t available")].exists)
        tap(say("Choose from your photos"))
        tap(say("Choose a photo: %@", word("Dinner")))
        tap(say("Add photos · %lld", 1))
        tap(say("Save and analyze"))
        let notice = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", word("Chicken with potatoes")))
            .firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 6))
        notice.tap()
        let retry = app.buttons[say("Try again")]
        XCTAssertTrue(retry.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts[say("No connection")].exists)
        retry.tap()
        XCTAssertTrue(app.buttons[say("About this result")].waitForExistence(timeout: 6))
        XCTAssertTrue(piece(app, word("Tent")).contains(word("Doorway up")))
        tap(say("Delete the meal"))
        tap(say("Delete"))
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("No meals yet")].exists)
    }

    @MainActor func testMealWaitingForNetworkLeavesByItself() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_OUTCOME": "offline"]
        app.launch()
        app.buttons[say("Add a meal")].tap()
        app.buttons[say("Take a photo")].tap()
        app.buttons[say("Save and analyze")].tap()
        let waiting = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Waiting for a connection")))
            .firstMatch
        XCTAssertTrue(waiting.waitForExistence(timeout: 6))
        waiting.tap()
        XCTAssertTrue(
            app.staticTexts[say("Your photos are saved. Nom Diaries will send them once you’re back online.")].exists)
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Waiting for the network"
        screen.lifetime = .keepAlways
        add(screen)
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_OUTCOME"] = nil
        app.launch()
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Result is ready"))).firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons[say("%lld coins", 11)].exists)
    }

    @MainActor func testPartialResultNamesWhatIsUnclear() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_OUTCOME": "uncertain"]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Partial result is ready")))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 8))
        ready.tap()
        XCTAssertTrue(
            app.staticTexts[say("Some ingredients are unclear") + ". " + say("You can fill in the other ingredients.")]
                .waitForExistence(timeout: 6))
        XCTAssertTrue(
            piece(app, word("Daisies")).contains(
                [word("broccoli"), word("carrots"), word("zucchini")].joined(separator: ", ")))
        XCTAssertTrue(piece(app, word("Tent")).contains(word("chickpeas")))
        XCTAssertTrue(app.staticTexts[say("Not clear yet: %@", word("grains") + ", " + say("dressing"))].exists)
        XCTAssertFalse(app.buttons[word("Basket")].exists, "an unclear product adds nothing to the camp")
        capture("Partial result")

        tap(say("Add ingredients"))
        let notes = app.textFields[say("For example, yogurt sauce")]
        XCTAssertTrue(notes.waitForExistence(timeout: 6))
        // The name from the analysis is a hint: only a name the person types is theirs.
        XCTAssertEqual(app.textFields[say("Name of the dish")].placeholderValue, word("Veggies with grains"))
        // What to answer is in sight where the answer is written, and not only on the result under this page.
        let asked = app.staticTexts.matching(
            NSPredicate(format: "label == %@", say("Not clear yet: %@", word("grains") + ", " + say("dressing"))))
        XCTAssertTrue(asked.allElementsBoundByIndex.contains(where: \.isHittable))
        capture("Answer to the questions")
        notes.tap()
        notes.typeText(say("With olive oil"))
        tap(say("Send the update"))
        XCTAssertTrue(app.buttons[word("Basket")].waitForExistence(timeout: 8))
        XCTAssertTrue(piece(app, word("Basket")).contains(say("%@ (added by you)", say("olive oil"))))
        XCTAssertTrue(app.staticTexts[say("Not clear yet: %@", word("grains") + ", " + say("dressing"))].exists)
        XCTAssertFalse(
            app.staticTexts[say("Some ingredients are unclear") + ". " + say("You can fill in the other ingredients.")]
                .exists)
        XCTAssertTrue(app.buttons[say("Edit")].exists)
        capture("Result with a named product")
        tap(say("About this result"))
        XCTAssertTrue(app.staticTexts[say("Your notes: %@", say("With olive oil"))].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts[say("Portion: %@.", say("Regular").lowercased())].exists)
        capture("Result details")
        tap(say("Close"))

        tap(say("Back to camp"))
        tap(say("Open today’s food journal"))
        // The line about the day keeps its sentence for whoever asks.
        let verdict = app.buttons[say("A mix of food groups")]
        XCTAssertTrue(verdict.waitForExistence(timeout: 6))
        XCTAssertEqual(
            verdict.value as? String,
            say(
                "Your meals have %@.",
                [say("protein"), say("fiber-rich carbs"), say("unsaturated fats"), say("fruits and vegetables")]
                    .joined(separator: ", ")))
        XCTAssertTrue((app.buttons[word("Fats")].value as? String ?? "").contains(say("olive oil")))
        capture("Day")
    }

    /// The simulator has no camera, so the person's own photos come through the gallery.
    /// `CHEWY_STORY_PICK` stands in for the system gallery, which a test cannot drive.
    @MainActor func testOwnPhotosAreStoredShownAndLimited() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_PHOTOS": "own", "CHEWY_STORY_PICK": "chicken",
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        // By day, whenever the test runs: at night the hero sleeps.
        tap(say("Time of day"))
        tap(say("Day"))
        tap(say("Add a meal"))
        XCTAssertTrue(app.staticTexts[say("The camera isn’t available")].waitForExistence(timeout: 6))
        tap(say("Choose from your photos"))
        let receipt = app.staticTexts[say("+%@ for this meal", say("%lld coins", 11))]
        XCTAssertTrue(receipt.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts[say("Chewy is happy") + ". " + say("Yay, you’re here!")].exists)
        capture("The first photo: the reward and the joy of Chewy")
        // A replaced photo takes the place of the old one: the entry stays at one photo.
        tap(say("Photo options"))
        tap(say("Replace from the library"))
        XCTAssertTrue(receipt.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons[say("Save and analyze")].exists, "back on the page of the entry")
        XCTAssertFalse(app.buttons[say("Photo %lld of %lld", 2, 2)].exists)
        for count in 2...6 {
            tap(say("Another from the library"))
            XCTAssertTrue(app.buttons[say("Photo %lld of %lld", count, count)].waitForExistence(timeout: 8))
        }
        XCTAssertTrue(app.staticTexts[say("Up to %lld photos per meal.", 6)].exists)
        XCTAssertFalse(app.buttons[say("Another from the library")].exists)
        XCTAssertFalse(app.buttons[say("Photo library")].exists)
        capture("Six own photos")
        tap(say("Photo options"))
        tap(say("Remove the photo"))
        XCTAssertTrue(app.buttons[say("Another from the library")].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts[say("Up to %lld photos per meal.", 6)].exists)
        tap(say("Save and analyze"))

        // The demo analysis knows the example dishes only.
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Ready · needs details")))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 10))
        XCTAssertTrue(ready.label.contains(say("Meal")))
        app.terminate()
        app.launch()
        tap(say("Open today’s food journal"))
        let meal = app.buttons
            .containing(
                NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", say("Meal"), say("%lld photos", 5))
            ).firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        capture("Own photos in the journal")
        meal.tap()
        XCTAssertTrue(
            app.staticTexts[say("Needs a few details") + ". " + say("Add the ingredients to get a result.")]
                .waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts[say("Not clear yet: %@", say("what’s in the dish"))].exists)
        capture("Own photo result")
        tap(say("Open the photo"))
        XCTAssertTrue(app.buttons[say("Photo %lld", 5)].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[say("Photo %lld", 1)].isSelected)
        XCTAssertFalse(app.buttons[say("Photo %lld", 6)].exists)
        capture("Own photo album")
        tap(say("Back to the meal"))

        // A dish nobody has named can be corrected without a name.
        tap(say("Add ingredients"))
        let send = app.buttons[say("Send the update")]
        XCTAssertTrue(send.waitForExistence(timeout: 6))
        XCTAssertTrue(send.isEnabled)
        capture("Correction of an own photo")
        send.tap()
        XCTAssertTrue(
            app.staticTexts[say("Needs a few details") + ". " + say("Add the ingredients to get a result.")]
                .waitForExistence(timeout: 10))
        tap(say("Delete the meal"))
        tap(say("Delete"))
        // Deleting returns to the journal of the day.
        XCTAssertTrue(app.staticTexts[say("No meals yet")].waitForExistence(timeout: 6))
    }

    @MainActor func testIntroductionShowsAnExampleAndOpensTheCamp() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_INTRO": "1"]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons[say("Add a meal")].exists)
        capture("Intro welcome")
        // Straight to the camp, and the introduction again at the next launch that asks for it.
        tap(say("Go straight to camp"))
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 6))
        let invitation = app.staticTexts[say("This is your camp")]
        XCTAssertTrue(invitation.waitForExistence(timeout: 6))
        capture("Invitation to the first meal")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 8))

        tap(say("Try an example"))
        XCTAssertTrue(app.staticTexts[say("Tap the chickpeas")].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts[say("Pick a food and see what changes at camp.")].exists)
        capture("Intro example")
        tap(say("Chickpeas"))
        XCTAssertTrue(app.staticTexts[say("Chickpeas and the tent")].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons[say("Chickpeas")].isSelected)
        XCTAssertFalse(app.buttons[say("Grains")].isSelected)
        XCTAssertTrue(app.staticTexts[say("Chickpeas have protein. It helps me put up the tent.")].exists)
        capture("Intro chickpeas")
        tap(say("Grains"))
        XCTAssertTrue(app.staticTexts[say("Grains and the campfire")].waitForExistence(timeout: 6))
        capture("Intro grains")
        tap(say("Veggies"))
        XCTAssertTrue(app.staticTexts[say("Veggies and the daisies")].waitForExistence(timeout: 6))
        capture("Intro vegetables")

        // Closed in the middle: the example goes on from the same product.
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_INTRO"] = nil
        app.launch()
        XCTAssertTrue(app.staticTexts[say("Veggies and the daisies")].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons[say("Veggies")].isSelected)
        tap(say("Back"))
        XCTAssertTrue(app.staticTexts[say("Hi, I’m Chewy!")].waitForExistence(timeout: 6))
        tap(say("Try an example"))
        tap(say("Go to my camp"))

        // The example left nothing in the person's own camp. It invites to the first meal until it is answered.
        XCTAssertTrue(invitation.waitForExistence(timeout: 6))
        tap(say("Later"))
        XCTAssertTrue(invitation.waitForNonExistence(timeout: 6))
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("No meals yet")].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts[say("Want a photo reminder?")].exists, "there is nothing to remind about yet")
        // The page keeps what the introduction began to tell.
        let words = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", say("Nuts and olive oil help Chewy stock up for the trail.")))
        XCTAssertFalse(words.firstMatch.exists)
        tap(say("How food changes the camp"))
        XCTAssertTrue(words.firstMatch.waitForExistence(timeout: 6))
        capture("How food changes the camp")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts[say("Hi, I’m Chewy!")].exists)
        XCTAssertFalse(invitation.exists)
    }

    /// The reminder is set on the page of today and comes at its time; a tap on it opens the camp.
    @MainActor func testReminderComesAtTheChosenTime() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        // A camp whose person has said "later": the line is there without a photo today, which would silence it.
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString,
            "CHEWY_TEST_SAVE": """
            {"version":5,"meals":[],"rewards":[],"coins":0,"multiplierTenths":10,"days":[],"owned":["garden-base"],\
            "garden":"garden-base","mirror":{},"reminder":{"choice":"later","minute":1080}}
            """,
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        tap(say("Open today’s food journal"))
        let line = app.buttons[say("Photo reminder")]
        XCTAssertTrue(line.waitForExistence(timeout: 8))
        XCTAssertEqual(line.value as? String, say("Off"))
        line.tap()
        XCTAssertTrue(app.staticTexts[say("When would you like a reminder?")].waitForExistence(timeout: 8))
        let clock = Calendar.current.dateComponents([.hour, .minute], from: .now.addingTimeInterval(180))
        let hour = clock.hour!, minute = String(format: "%02d", clock.minute!)
        let wheels = app.pickerWheels, half = hour < 12 ? "AM" : "PM", halves = wheels.count == 3
        if halves {
            // The last wheel first: half a day turns the hours too. And once more: the hours turn it on their way past twelve.
            wheels.element(boundBy: 2).adjust(toPickerWheelValue: half)
            wheels.element(boundBy: 0).adjust(toPickerWheelValue: String((hour + 11) % 12 + 1))
            wheels.element(boundBy: 2).adjust(toPickerWheelValue: half)
        } else {
            wheels.element(boundBy: 0).adjust(toPickerWheelValue: String(format: "%02d", hour))
        }
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: minute)
        capture("The time of the reminder")
        tap(say("Save"))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // The system asks once for each installation.
        let allow = springboard.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 6) { allow.tap() }
        XCTAssertTrue(line.waitForExistence(timeout: 8))
        let chosen = line.value as? String ?? ""
        XCTAssertTrue(chosen.contains(":" + minute) && (!halves || chosen.contains(half)), chosen)
        capture("The reminder is on")

        XCUIDevice.shared.press(.home)
        let call = springboard.descendants(matching: .any)
            .matching(
                NSPredicate(format: "label CONTAINS %@", say("%@ is waiting by the campfire. Stop by?", say("Chewy")))
            )
            .firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 240))
        capture("The reminder")
        call.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        line.tap()
        tap(say("Turn off"))
        XCTAssertTrue(line.waitForExistence(timeout: 8))
        XCTAssertEqual(line.value as? String, say("Off"))
    }

    /// Nothing of a meal leaves the phone before the person has said yes, and they can take it back.
    @MainActor func testPhotosWaitForConsentThatCanBeTakenBack() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        // Nobody listens at this address: what is allowed to leave waits for the connection.
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_ANALYSIS_SERVER": "http://127.0.0.1:9",
            "CHEWY_ANALYSIS_PARTNER": "gemini",
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func meal(_ status: String) -> XCUIElement {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", status)).firstMatch
        }
        let question = app.staticTexts[say("May Nom Diaries send your meal photos for analysis?")]
        tap(say("Add a meal"))
        XCTAssertFalse(question.exists)
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        XCTAssertTrue(question.waitForExistence(timeout: 6))
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Google Gemini")).firstMatch.exists,
            "the page names who gets the photos")
        capture("May the photos be sent")
        tap(say("Not now"))

        // The entry and its coins are there, and it says what it waits for, after a relaunch too.
        XCTAssertTrue(meal(say("Waiting for your OK")).waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons[say("%lld coins", 11)].exists)
        app.terminate()
        app.launch()
        XCTAssertTrue(meal(say("Waiting for your OK")).waitForExistence(timeout: 8))
        XCTAssertFalse(question.exists, "the question is not repeated by itself")
        meal(say("Waiting for your OK")).tap()
        XCTAssertTrue(app.staticTexts[say("Nom Diaries needs your OK")].waitForExistence(timeout: 6))
        capture("An entry that waits for consent")
        tap(say("See what’s sent"))
        XCTAssertTrue(question.waitForExistence(timeout: 6))
        tap(say("I agree"))
        XCTAssertTrue(app.staticTexts[say("No connection")].waitForExistence(timeout: 12))
        tap(say("Back to camp"))

        // The next meal goes without a question.
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        XCTAssertTrue(meal(say("Waiting for a connection")).waitForExistence(timeout: 12))
        XCTAssertFalse(question.exists)

        tap(say("Time of day and privacy"))
        tap(say("Privacy"))
        XCTAssertTrue(app.staticTexts[say("Your photos and privacy")].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons[say("I agree")].exists)
        capture("Photos and privacy")
        tap(say("Stop sending photos"))
        XCTAssertTrue(app.alerts.buttons[say("Cancel")].waitForExistence(timeout: 6))
        app.alerts.buttons[say("Cancel")].tap()
        tap(say("Stop sending photos"))
        XCTAssertTrue(app.alerts.buttons[say("Stop and delete")].waitForExistence(timeout: 6))
        app.alerts.buttons[say("Stop and delete")].tap()
        XCTAssertTrue(meal(say("Waiting for your OK")).waitForExistence(timeout: 6))
        XCTAssertFalse(meal(say("Waiting for a connection")).exists)

        // Someone who does not want an analysis can take the meal away, and hears that the photos go with it.
        meal(say("Waiting for your OK")).tap()
        tap(say("Meal details"))
        tap(say("Delete the meal"))
        XCTAssertTrue(
            app.alerts.staticTexts[say("The meal and its photos will leave the journal. You keep the coins.")]
                .waitForExistence(timeout: 6))
        capture("Deleting a meal that waits")
        app.alerts.buttons[say("Delete")].tap()
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 6))
    }

    /// A correction sends the photos too, so it asks the same question, and the result it corrects stays.
    @MainActor func testCorrectionAsksForConsentToo() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        // The first result comes from the demo, which sends nothing and asks nothing.
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString]
        app.launch()
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Save and analyze"))
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Result is ready"))).firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 12))
        app.terminate()
        app.launchEnvironment["CHEWY_ANALYSIS_SERVER"] = "http://127.0.0.1:9"
        app.launchEnvironment["CHEWY_ANALYSIS_PARTNER"] = "gemini"
        app.launch()
        XCTAssertTrue(ready.waitForExistence(timeout: 8))
        ready.tap()
        tap(say("Edit"))
        tap(say("Send the update"))
        let question = app.staticTexts[say("May Nom Diaries send your meal photos for analysis?")]
        XCTAssertTrue(question.waitForExistence(timeout: 6))
        tap(say("Not now"))
        XCTAssertTrue(app.staticTexts[say("Nom Diaries needs your OK")].waitForExistence(timeout: 6))
        tap(say("Open the previous result"))
        XCTAssertTrue(app.buttons[word("Tent")].waitForExistence(timeout: 6))
    }

    /// A build with the key of the counts says so before anything is counted, and the person can turn them off.
    @MainActor func testCountsAreAnnouncedAndCanBeTurnedOff() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_TEST_USAGE": "1", "CHEWY_STORY_INTRO": "1",
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let words = say(
            "To get better, Nom Diaries counts visits, meals sent and purchases. Photos, foods and names aren’t part of it. To turn it off, tap the name of the place at camp, then Privacy."
        )
        let notice = app.staticTexts.matching(NSPredicate(format: "label == %@", words)).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 8))
        capture("The first screen with the counts")
        tap(say("Go straight to camp"))
        tap(say("Later"))
        let counts = app.switches.firstMatch
        for expected in ["1", "0"] {
            tap(say("Time of day and privacy"))
            tap(say("Privacy"))
            XCTAssertTrue(counts.waitForExistence(timeout: 6))
            XCTAssertEqual(counts.value as? String, expected)
            // The demo sends no photos, so there is nothing else to decide.
            XCTAssertFalse(app.buttons[say("I agree")].exists)
            if expected == "1" {
                capture("The counts can be turned off")
                counts.switches.firstMatch.tap()
                XCTAssertEqual(counts.value as? String, "0")
            }
            app.terminate()
            app.launchEnvironment["CHEWY_STORY_INTRO"] = nil
            app.launch()
        }
    }

    /// The app asks a running `server/` with the mock provider instead of the demo. Skipped without its address:
    /// `TEST_RUNNER_CHEWY_ANALYSIS_SERVER=http://127.0.0.1:8787 xcodebuild test …`
    @MainActor func testOwnPhotoIsAnalysedByTheLocalServer() throws {
        guard let server = ProcessInfo.processInfo.environment["CHEWY_ANALYSIS_SERVER"] else {
            throw XCTSkip("The address of the analysis server is not given.")
        }
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = [
            "CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_PHOTOS": "own", "CHEWY_STORY_PICK": "chicken",
            "CHEWY_ANALYSIS_SERVER": server,
        ]
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        tap(say("Add a meal"))
        tap(say("Choose from your photos"))
        XCTAssertTrue(app.staticTexts[say("+%@ for this meal", say("%lld coins", 11))].waitForExistence(timeout: 8))
        tap(say("Save and analyze"))
        tap(say("I agree"))
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 6))
        // The server keeps the job, so the answer finds the meal after the app was closed.
        app.terminate()
        app.launch()
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("Ready · needs details")))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 15))
        ready.tap()
        XCTAssertTrue(
            app.staticTexts[say("Needs a few details") + ". " + say("Add the ingredients to get a result.")]
                .waitForExistence(timeout: 6))
        // The words of the server's mock, not of the demo.
        let unknown = app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "mock"))
        XCTAssertTrue(unknown.firstMatch.exists)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Answer of the local server"
        attachment.lifetime = .keepAlways
        add(attachment)
        tap(say("Delete the meal"))
        tap(say("Delete"))
        tap(say("Open today’s food journal"))
        XCTAssertTrue(app.staticTexts[say("No meals yet")].waitForExistence(timeout: 6))
    }

    /// At a stop, a tap on a built piece sends Chewy to its activity and a tap on him brings him back, as
    /// the story «Путешествие · Живой лагерь»; a piece not built for its activity takes no tap.
    @MainActor func testTappingAPieceSendsChewyToIt() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_STAGE": "0"]
        app.launch()
        XCTAssertTrue(
            app.buttons[word("Watering the garden")].waitForExistence(timeout: 8), "the garden can always be watered")
        XCTAssertFalse(app.buttons[word("Warming up by the fire")].exists, "an unlit fire takes no tap")
        XCTAssertFalse(app.buttons[word("Checking the supplies")].exists, "empty supplies take no tap")
        app.terminate()

        app.launchEnvironment["CHEWY_STORY_STAGE"] = "2"
        app.launch()
        // In the morning the routine never goes to the fire by itself, yet a tap may send him there.
        let phase = app.buttons[say("Time of day")]
        XCTAssertTrue(phase.waitForExistence(timeout: 8))
        phase.tap()
        let morning = app.buttons[say("Morning")]
        XCTAssertTrue(morning.waitForExistence(timeout: 4))
        morning.tap()
        let fire = app.buttons[word("Warming up by the fire")]
        XCTAssertTrue(fire.waitForExistence(timeout: 8))
        XCTAssertFalse(fire.isSelected)
        fire.tap()
        let selected = NSPredicate(format: "isSelected == true")
        wait(for: [expectation(for: selected, evaluatedWith: fire)], timeout: 3)
        let chewy = app.buttons[word("In the clearing")]
        XCTAssertTrue(chewy.waitForExistence(timeout: 5), "at the fire, Chewy himself takes a tap")
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Chewy at the fire"
        screen.lifetime = .keepAlways
        add(screen)
        chewy.tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == false"), evaluatedWith: fire)], timeout: 3)
        XCTAssertFalse(chewy.exists, "back on the clearing")
    }

    @MainActor func testPhotosSurviveClosingBeforeSending() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        tap(say("Add a meal"))
        tap(say("Photo library"))
        tap(say("Choose a photo: %@", word("Breakfast")))
        tap(say("Choose a photo: %@", word("Lunch")))
        XCTAssertTrue(
            app.buttons[say("Choose a photo: %@", word("Lunch"))].isSelected, "a tall photo below must not take the tap"
        )
        XCTAssertFalse(app.buttons[say("Choose a photo: %@", word("Dinner"))].isSelected)
        tap(say("Add photos · %lld", 2))
        // The portion is one of three bowls on the page of the entry.
        tap(say("Portion: %@", say("Large").lowercased()))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons[say("%lld coins", 11)].waitForExistence(timeout: 6))
        tap(say("Add a meal"))
        XCTAssertTrue(app.buttons[say("Photo %lld of %lld", 2, 2)].waitForExistence(timeout: 6))
        XCTAssertTrue(
            app.buttons[say("Portion: %@", say("Large").lowercased())].isSelected, "the entry comes back as it was left"
        )
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Continued entry"
        screen.lifetime = .keepAlways
        add(screen)
        tap(say("Save and analyze"))
        let meal = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", word("Oatmeal with berries")))
            .firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons[say("%lld coins", 11)].exists, "one reward for one meal")
        meal.tap()
        XCTAssertTrue(app.buttons[say("About this result")].waitForExistence(timeout: 8))
        tap(say("Back to camp"))

        // Leaving on purpose drops the photos.
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        tap(say("Back"))
        tap(say("Leave"))
        tap(say("Add a meal"))
        XCTAssertTrue(app.buttons[say("Take a photo")].waitForExistence(timeout: 6))
    }

    /// A photo taken yesterday and never sent does not swallow the meals of today.
    @MainActor func testEntryOfYesterdayIsSettledFirst() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        // The same wall-clock time on adjacent dates, away from midnight.
        let hourUTC = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: .now).hour!
        let zones =
            (9...10).contains(hourUTC)
            ? ("Etc/GMT+12", "Etc/GMT-12") : ("Pacific/Honolulu", "Pacific/Kiritimati")
        app.launchEnvironment["TZ"] = zones.0
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        func meal(_ title: String) -> XCUIElement {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        }
        tap(say("Add a meal"))
        tap(say("Take a photo"))
        XCTAssertTrue(app.buttons[say("Save and analyze")].waitForExistence(timeout: 6))
        app.terminate()

        app.launchEnvironment["TZ"] = zones.1
        app.launch()
        tap(say("Add a meal"))
        let waiting = app.staticTexts[say("This meal hasn’t been sent yet")]
        XCTAssertTrue(waiting.waitForExistence(timeout: 6))
        // Nothing is decided by leaving the page.
        tap(say("Back"))
        tap(say("Add a meal"))
        XCTAssertTrue(waiting.waitForExistence(timeout: 6))
        tap(say("Save and analyze"))
        // The camera is ready for the meal of today, which brings its own coins and its own day.
        tap(say("Photo library"))
        tap(say("Choose a photo: %@", word("Breakfast")))
        tap(say("Add photos · %lld", 1))
        XCTAssertTrue(app.staticTexts[say("+%@ for this meal", say("%lld coins", 12))].waitForExistence(timeout: 5))
        tap(say("Save and analyze"))
        tap(say("Open today’s food journal"))
        XCTAssertTrue(meal(word("Oatmeal with berries")).waitForExistence(timeout: 6))
        // Yesterday's entry stands apart until its result has been seen, and it belongs to its own day.
        let earlier = app.staticTexts[say("From earlier days")]
        XCTAssertTrue(earlier.exists)
        XCTAssertLessThan(meal(word("Oatmeal with berries")).frame.minY, earlier.frame.minY)
        XCTAssertLessThan(earlier.frame.minY, meal(word("Veggies with grains")).frame.minY)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", say("Day · %@", ""))).firstMatch.tap()
        XCTAssertTrue(app.staticTexts[say("A day at camp")].waitForExistence(timeout: 6))
        XCTAssertTrue(meal(word("Veggies with grains")).waitForExistence(timeout: 6))
        XCTAssertFalse(meal(word("Oatmeal with berries")).exists)
    }

    /// A camp that does not open says so and has a way out, instead of an empty camp where nothing works.
    @MainActor func testUnreadableCampHasAWayOut() {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_TEST_SAVE": "{"]
        app.launch()
        let page = app.staticTexts[say("The camp won’t open")]
        XCTAssertTrue(page.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons[say("Add a meal")].exists)
        app.buttons[say("Try opening it again")].tap()
        XCTAssertTrue(app.alerts.staticTexts[say("Couldn’t open your saved camp.")].waitForExistence(timeout: 6))
        app.alerts.buttons[say("Close")].tap()
        app.buttons[say("Start a new camp")].tap()
        XCTAssertTrue(app.alerts.buttons[say("Cancel")].waitForExistence(timeout: 6))
        app.alerts.buttons[say("Cancel")].tap()
        XCTAssertTrue(page.exists)
        app.buttons[say("Start a new camp")].tap()
        XCTAssertTrue(app.alerts.buttons[say("Start a new camp")].waitForExistence(timeout: 6))
        app.alerts.buttons[say("Start a new camp")].tap()
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 8))
        app.terminate()
        app.launchEnvironment["CHEWY_TEST_SAVE"] = nil
        app.launch()
        XCTAssertTrue(app.buttons[say("Add a meal")].waitForExistence(timeout: 8))
        XCTAssertFalse(page.exists)
    }

    @MainActor func testFindingIsSavedAndCanBeWorn() throws {
        continueAfterFailure = false
        let app = XCUIApplication.speaking()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        // The walks nearby open only when something tells how much the person moves.
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = "0"
        app.launch()
        app.buttons[say("Journey")].tap()
        app.buttons[say("Explore nearby")].tap()
        app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", say("Quiet Shore"))).firstMatch.tap()
        XCTAssertTrue(app.staticTexts[say("The start of a little adventure")].exists)
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = "2000"
        app.launch()
        let discovery = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", say("See the finds")))
            .firstMatch
        XCTAssertTrue(discovery.waitForExistence(timeout: 5))
        discovery.tap()
        XCTAssertTrue(app.staticTexts[word("Shore bucket hat")].firstMatch.exists)
        app.buttons[say("Try it on")].tap()
        app.buttons[say("Wear it")].tap()
        XCTAssertTrue(app.buttons[say("Take the hat off")].exists)
        XCTAssertTrue(app.buttons[say("Back to the area")].exists)
        app.terminate()
        // What was found stays, even when the walks are closed.
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = nil
        app.launch()
        app.buttons[say("Backpack")].tap()
        app.buttons[say("Finds")].tap()
        XCTAssertTrue(app.buttons[say("Take the hat off")].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons[say("Back to the area")].exists)
    }
}
