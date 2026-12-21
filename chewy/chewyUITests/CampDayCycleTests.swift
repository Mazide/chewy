import XCTest

final class CampDayCycleTests: XCTestCase {
    @MainActor func testTwoMealsBecomeHistoryOnTheNextLocalDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        // These zones have the same wall-clock time on adjacent dates. Only the
        // app under test sees the override. Keep the fixture clear of midnight.
        let hourUTC = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: .now).hour!
        let zones = (9...10).contains(hourUTC)
            ? ("Etc/GMT+12", "Etc/GMT-12") : ("Pacific/Honolulu", "Pacific/Kiritimati")
        app.launchEnvironment["TZ"] = zones.0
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
        let firstMeal = "Овощи с гарниром"
        let secondMeal = "Овсянка с ягодами"
        let balance = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "22 монеты")).firstMatch

        tap("Время суток")
        tap("День")
        capture("01 · Лагерь до еды")
        tap("Добавить еду")
        tap("Снять блюдо")
        tap("Сохранить и разобрать")
        row(firstMeal).tap()
        XCTAssertTrue(app.buttons["Палатка"].waitForExistence(timeout: 8))
        XCTAssertTrue(piece("Палатка").contains("Поднят вход"))
        XCTAssertTrue(piece("Ромашки").contains("Бутоны"))
        XCTAssertTrue(piece("Костёр").contains("Первое пламя"), "chickpeas feed the fire too")
        tap("В лагерь")
        XCTAssertTrue(app.staticTexts["Листья → Бутоны"].waitForExistence(timeout: 5))
        capture("02 · Палатка, костёр и ромашки после первого фото")

        tap("Добавить еду")
        tap("Галерея")
        tap("Выбрать фото: Завтрак")
        tap("Добавить фото · 1")
        tap("Сохранить и разобрать")
        row(secondMeal).tap()
        XCTAssertTrue(app.buttons["Ромашки"].waitForExistence(timeout: 8))
        XCTAssertTrue(piece("Ромашки").contains("Цветы"))
        tap("В лагерь")
        XCTAssertTrue(app.staticTexts["Бутоны → Цветы"].waitForExistence(timeout: 5))
        capture("03 · Ромашки после второй записи")
        XCTAssertTrue(balance.exists)

        app.terminate()
        app.launchEnvironment["TZ"] = zones.1
        app.launch()
        XCTAssertTrue(balance.waitForExistence(timeout: 6))
        capture("04 · Та же стоянка в новый день")
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(app.staticTexts["Сегодня пока без записей"].waitForExistence(timeout: 6))
        XCTAssertFalse(row(firstMeal).exists)
        XCTAssertFalse(row(secondMeal).exists)
        XCTAssertTrue(app.staticTexts["История еды"].exists)
        let previousDay = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "День · ")).firstMatch
        previousDay.tap()
        XCTAssertTrue(app.staticTexts["День на стоянке"].waitForExistence(timeout: 6))
        XCTAssertTrue(row(firstMeal).exists)
        XCTAssertTrue(row(secondMeal).exists)
        // The pieces of that day, as its meals left them.
        XCTAssertTrue(piece("Овощи и фрукты").contains("Цветы"))
        capture("05 · Вчерашние записи и запасы")
        row(secondMeal).tap()
        XCTAssertTrue(app.buttons["Ромашки"].waitForExistence(timeout: 6))
        XCTAssertTrue(piece("Ромашки").contains("Цветы"))
        // A past day has nothing to show in the camp of today.
        tap("Костёр")
        XCTAssertTrue(app.staticTexts["Костёр · углеводы"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Показать в лагере · Костёр"].exists)
        tap("К дню")
        XCTAssertTrue(row(firstMeal).exists)
    }
}
