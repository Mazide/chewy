import XCTest

/// One walk through every screen of the app that keeps a picture of each, for reviews of the design.
/// It checks only that each screen can be reached; what a screen must say is checked elsewhere.
final class ScreenTourTests: XCTestCase {
    @MainActor func testTourOfTheScreens() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        var number = 0
        func capture(_ name: String) {
            number += 1
            // A page takes a moment to arrive: the picture is of where it stops.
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
        func meal(_ title: String) -> XCUIElement {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        }

        XCTAssertTrue(app.buttons["Добавить еду"].waitForExistence(timeout: 8))
        capture("camp")
        tap("Открыть дневник еды за сегодня")
        capture("today-empty")
        tap("Свернуть дневник")

        tap("Добавить еду")
        capture("camera")
        tap("Снять блюдо")
        capture("entry-one-photo")
        tap("Порция: большая")
        capture("entry-portion")
        tap("Порция: обычная")
        tap("Ещё фото этого блюда")
        capture("camera-next-photo")
        tap("Снять кадр")
        capture("entry-two-photos")
        tap("Сохранить и разобрать")
        capture("camp-waiting")

        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(meal("Овощи с гарниром").waitForExistence(timeout: 8))
        capture("today-waiting")
        meal("Овощи с гарниром").tap()
        XCTAssertTrue(app.buttons["Уточнить"].waitForExistence(timeout: 12))
        capture("result")
        tap("Подробнее о разборе")
        capture("result-details")
        if app.buttons["Закрыть"].exists { tap("Закрыть") }
        tap("Костёр")
        capture("result-words")
        tap("Показать в лагере · Костёр")
        capture("camp-piece")
        tap("К разбору")
        tap("Открыть снимок блюда")
        capture("album")
        tap("К записи")
        tap("Уточнить")
        capture("correction")
        let notes = app.textFields["Например, соус с йогуртом"]
        notes.tap()
        notes.typeText("с йогуртом")
        capture("correction-writing")
        tap("К разбору")
        tap("Выйти")
        tap("В лагерь")
        capture("camp-after-meal")

        // A second dish, from the gallery, so that the day has two entries.
        tap("Добавить еду")
        tap("Галерея")
        capture("gallery")
        tap("Выбрать фото: Завтрак")
        tap("Добавить фото · 1")
        tap("Сохранить и разобрать")
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(meal("Овсянка с ягодами").waitForExistence(timeout: 8))
        // The demo analysis answers in two seconds.
        XCTAssertTrue(
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Овсянка", "готов"))
                .firstMatch.waitForExistence(timeout: 12))
        capture("today-two-meals")
        tap("Свернуть дневник")

        tap("Рюкзак")
        capture("backpack")
        tap("Магазин")
        capture("shop")
        tap("Находки")
        capture("findings")
        tap("Назад")
        tap("В лагерь")
        tap("Путь")
        capture("path")
        tap("Исследовать рядом")
        capture("vicinity")
        tap("К карте")
        tap("В лагерь")
        tap("Зеркало")
        capture("mirror")
        tap("Отмена")
    }
}
