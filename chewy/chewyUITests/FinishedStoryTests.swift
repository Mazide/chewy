import XCTest

final class FinishedStoryTests: XCTestCase {
    // Compare rendered pixels at a fixed resolution. PNG encoding and edge
    // antialiasing may differ slightly after the navigation zoom.
    @MainActor private func portraitPixels(_ element: XCUIElement) -> [UInt8] {
        let width = 80, height = 160
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let image = element.screenshot().image.cgImage!
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                    bitsPerComponent: 8, bytesPerRow: width * 4,
                                    space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return bytes
    }

    /// What a piece of the camp says about the meal on its result:
    /// «Листья → Бутоны. клубника, голубика · овощи и фрукты».
    @MainActor private func piece(_ app: XCUIApplication, _ name: String) -> String {
        app.buttons[name].firstMatch.value as? String ?? ""
    }

    private func assertSamePortrait(_ lhs: [UInt8], _ rhs: [UInt8], file: StaticString = #filePath, line: UInt = #line) {
        let delta = zip(lhs, rhs).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        XCTAssertLessThan(Double(delta) / Double(lhs.count), 0.5, file: file, line: line)
    }

    @MainActor func testMirrorLayersPreviewCancelAndPersist() {
        continueAfterFailure = false
        let app = XCUIApplication()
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

        tap("Зеркало")
        capture("Тело")
        func select(_ category: String, _ item: String) {
            tap(category)
            let before = reflection()
            let button = app.buttons[item].firstMatch
            for _ in 0..<3 where !button.isHittable { app.scrollViews.firstMatch.swipeUp() }
            tap(item)
            XCTAssertTrue(button.isSelected, item)
            XCTAssertFalse(before == reflection(), item)
        }
        select("Тело", "Женское")
        select("Тело", "Оттенок кожи: Бронзовый")
        select("Лицо", "Веснушки")
        select("Лицо", "Усы")
        select("Волосы", "Кудри")
        select("Шляпы", "Вязаная шапка")
        XCTAssertFalse(app.buttons["Панама у берега"].exists)
        tap("Волосы")
        let hatted = reflection()
        app.switches["Показать шляпу"].tap()
        XCTAssertFalse(hatted == reflection())
        select("Очки", "Монокль")
        capture("Очки")
        select("Верх", "Лавовая куртка")
        select("Штаны", "Карго")
        select("Штаны", "Цвет низа: Мох")
        select("Обувь", "Сапоги-лягушки")
        let dressed = reflection()
        capture("Обувь")
        tap("Готово")
        capture("Образ в лагере")
        app.terminate()
        app.launch()
        tap("Зеркало")
        XCTAssertTrue(app.buttons["Женское"].isSelected)
        assertSamePortrait(reflection(), dressed)
        select("Верх", "Плащ-лягушка")
        tap("Отмена")
        tap("Зеркало")
        assertSamePortrait(reflection(), dressed)
        tap("Волосы")
        XCTAssertTrue(app.buttons["Кудри"].isSelected)
        tap("Тело")
        tap("Мужское")
        tap("В лагерь")
        tap("Зеркало")
        XCTAssertTrue(app.buttons["Женское"].isSelected)
    }

    @MainActor func testMirrorCombinesOwnedOutfitAndProp() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), label)
            button.tap()
        }
        tap("Добавить еду")
        tap("Снять блюдо")
        tap("Сохранить и разобрать")
        tap("Рюкзак")
        for (category, item) in [("Наряды", "Походный наряд"), ("Реквизит", "Палочка с зефиром")] {
            tap("Магазин")
            tap(category)
            app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", item)).firstMatch.tap()
            tap("Купить · 5 монет")
            tap("Купить за 5 монет")
        }
        tap("В лагерь")
        tap("Зеркало")
        tap("Верх")
        let hero = app.images["mirror-reflection"]
        let plain = portraitPixels(hero)
        tap("Походная куртка")
        let trail = portraitPixels(hero)
        XCTAssertFalse(trail == plain)
        let prop = app.switches["Палочка с зефиром"]
        if !prop.isHittable { app.scrollViews.firstMatch.swipeUp() }
        prop.tap()
        let equipped = portraitPixels(hero)
        XCTAssertFalse(equipped == trail)
        tap("Готово")
        tap("Зеркало")
        assertSamePortrait(portraitPixels(hero), equipped)
    }

    @MainActor func testMealSurvivesRelaunchAndChangesCamp() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Открыть дневник еды за сегодня")
        tap("Добавить еду")
        capture("Camera")
        tap("Галерея")
        capture("Gallery")
        tap("Выбрать фото: Завтрак")
        tap("Добавить фото · 1")
        XCTAssertTrue(app.staticTexts["+11 монет за запись"].waitForExistence(timeout: 5))
        tap("Ещё фото этого блюда")
        tap("Снять кадр")
        capture("Two photos")
        tap("Сохранить и разобрать")
        let meal = app.buttons.containing(
            NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Овсянка с ягодами", "2 фото")
        ).firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        meal.tap()
        // The result has come when the words behind its drawings can be opened.
        let result = app.buttons["Подробнее о разборе"]
        XCTAssertTrue(result.waitForExistence(timeout: 28))
        XCTAssertTrue(piece(app, "Костёр").contains("овсянка"))
        XCTAssertTrue(piece(app, "Ромашки").contains("клубника, голубика"))
        XCTAssertFalse(app.buttons["Палатка"].exists, "a piece the meal did not feed stays off the page")
        capture("Result")
        tap("Открыть снимок блюда")
        // The small prints of the album say which photo is open and how many there are.
        XCTAssertTrue(app.buttons["Фото 1"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Фото 1"].isSelected)
        XCTAssertFalse(app.buttons["Фото 3"].exists)
        tap("Фото 2")
        XCTAssertTrue(app.buttons["Фото 2"].isSelected)
        tap("К записи")
        // A tap on a piece spells its link to the meal out and offers to show the piece in the camp.
        tap("Костёр")
        XCTAssertTrue(app.staticTexts["Костёр · углеводы"].waitForExistence(timeout: 4))
        capture("Result with the words of a piece")
        tap("Показать в лагере · Костёр")
        tap("К разбору")
        tap("Уточнить")
        tap("Отправить уточнение")
        tap("Открыть прежний разбор")
        XCTAssertTrue(app.staticTexts["Прежний разбор · готовится уточнение"].waitForExistence(timeout: 4))
        XCTAssertTrue(piece(app, "Костёр").contains("овсянка"))
        tap("К уточнению")
        app.buttons["Детали записи"].tap()
        tap("Отменить уточнение")
        tap("Отменить")
        XCTAssertTrue(result.waitForExistence(timeout: 6))
        tap("В лагерь")
        tap("Рюкзак")
        tap("Магазин")
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Цветы")).firstMatch.exists)
        tap("Купить · 5 монет")
        tap("Купить за 5 монет")
        // The camp behind the backpack already wears the flowers: the look is applied from the sheet.
        tap("Применить")
        XCTAssertTrue(app.staticTexts["Сейчас в твоём лагере."].exists)
        tap("В лагерь")
        tap("Зеркало")
        tap("Волосы")
        tap("Кудри")
        tap("Готово")
        tap("Зеркало")
        tap("Волосы")
        XCTAssertTrue(
            app.buttons["Кудри"].isSelected)
        tap("Отмена")
        tap("Путь")
        tap("Исследовать рядом")
        let route = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Тихий берег")).firstMatch
        route.tap()
        XCTAssertTrue(app.staticTexts["Начало маленького приключения"].exists)
        tap("К карте")
        tap("В лагерь")
    }

    @MainActor func testShopSceneryAndLocalTime() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Время суток")
        tap("Ночь")
        XCTAssertEqual(app.buttons["Время суток"].value as? String, "Ночь")
        tap("Добавить еду")
        tap("Снять блюдо")
        tap("Сохранить и разобрать")
        tap("Рюкзак")
        tap("Магазин")
        // The supplies fill one of five looks; a light only decorates the camp, and it starts without one.
        tap("Припасы")
        let shelf = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Полка из веток")).firstMatch
        XCTAssertTrue(shelf.waitForExistence(timeout: 6))
        saveShot("Припасы")
        tap("Свет")
        let lantern = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Масляный фонарь")).firstMatch
        XCTAssertTrue(lantern.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Без фонаря")).firstMatch.exists)
        saveShot("Свет")
        tap("Фоны")
        let lake = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", "Тихое озеро", "тропа")).firstMatch
        XCTAssertTrue(lake.waitForExistence(timeout: 6))
        lake.tap()
        saveShot("Каталог фонов")
        tap("Посмотреть в лагере")
        saveShot("Озеро ночью — примерка")
        tap("Купить · 5 монет")
        tap("Купить за 5 монет")
        tap("Применить")
        XCTAssertTrue(app.staticTexts["Сейчас в твоём лагере."].exists)
        tap("В лагерь")
        app.terminate()
        app.launch()
        XCTAssertEqual(app.buttons["Время суток"].value as? String, "Ночь")
        saveShot("Купленное озеро после запуска")
        tap("Время суток")
        tap("Авто")
        tap("Зеркало")
        tap("Готово")
        tap("Рюкзак")
        tap("Фоны")
        XCTAssertTrue(app.staticTexts["Сейчас в твоём лагере."].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Тихое озеро"].firstMatch.exists)
        // A trail shows the first stop of its place, as the camp draws it.
        tap("Магазин")
        let trail = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Грибной лес · тропа")).firstMatch
        for _ in 0..<4 where !trail.isHittable { app.swipeUp() }
        XCTAssertTrue(trail.isHittable)
        saveShot("Тропы")
    }

    @MainActor func testGalleryOnlyOfflineRetryAndDelete() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Добавить еду")
        XCTAssertTrue(app.staticTexts["Камера недоступна"].exists)
        tap("Выбрать из галереи")
        tap("Выбрать фото: Ужин")
        tap("Добавить фото · 1")
        tap("Сохранить и разобрать")
        let notice = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Курица с картофелем")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 6))
        notice.tap()
        let retry = app.buttons["Повторить разбор"]
        XCTAssertTrue(retry.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Нет связи"].exists)
        retry.tap()
        XCTAssertTrue(app.buttons["Подробнее о разборе"].waitForExistence(timeout: 6))
        XCTAssertTrue(piece(app, "Палатка").contains("Поднят вход"))
        tap("Удалить запись")
        tap("Удалить")
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(app.staticTexts["Пока нет записей"].exists)
    }

    @MainActor func testMealWaitingForNetworkLeavesByItself() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_OUTCOME": "offline"]
        app.launch()
        app.buttons["Добавить еду"].tap()
        app.buttons["Снять блюдо"].tap()
        app.buttons["Сохранить и разобрать"].tap()
        let waiting = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Ждёт связи")).firstMatch
        XCTAssertTrue(waiting.waitForExistence(timeout: 6))
        waiting.tap()
        XCTAssertTrue(app.staticTexts["Снимки сохранены. Отправим их сами, когда появится связь."].exists)
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Waiting for the network"
        screen.lifetime = .keepAlways
        add(screen)
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_OUTCOME"] = nil
        app.launch()
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Разбор готов")).firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["11 монет"].exists)
    }

    @MainActor func testPartialResultNamesWhatIsUnclear() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Добавить еду")
        tap("Снять блюдо")
        tap("Сохранить и разобрать")
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Готов частичный разбор"))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 8))
        ready.tap()
        XCTAssertTrue(
            app.staticTexts["Состав понятен частично. Остальные ингредиенты можно уточнить."]
                .waitForExistence(timeout: 6))
        XCTAssertTrue(piece(app, "Ромашки").contains("брокколи, морковь, кабачок"))
        XCTAssertTrue(piece(app, "Палатка").contains("нут"))
        XCTAssertTrue(app.staticTexts["Неясно: крупа, заправка"].exists)
        XCTAssertFalse(app.buttons["Корзинка"].exists, "an unclear product adds nothing to the camp")
        capture("Partial result")

        tap("Уточнить состав")
        let notes = app.textFields["Например, соус с йогуртом"]
        XCTAssertTrue(notes.waitForExistence(timeout: 6))
        notes.tap()
        notes.typeText("С оливковым маслом")
        tap("Отправить уточнение")
        XCTAssertTrue(app.buttons["Корзинка"].waitForExistence(timeout: 8))
        XCTAssertTrue(piece(app, "Корзинка").contains("оливковое масло (с твоих слов)"))
        XCTAssertTrue(app.staticTexts["Неясно: крупа, заправка"].exists)
        XCTAssertFalse(app.staticTexts["Состав понятен частично. Остальные ингредиенты можно уточнить."].exists)
        XCTAssertTrue(app.buttons["Уточнить"].exists)
        capture("Result with a named product")
        tap("Подробнее о разборе")
        XCTAssertTrue(app.staticTexts["Твои детали: С оливковым маслом"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Порция: обычная."].exists)
        capture("Result details")
        tap("Закрыть")

        tap("В лагерь")
        tap("Открыть дневник еды за сегодня")
        // The line about the day keeps its sentence for whoever asks.
        let verdict = app.buttons["Разные группы на месте"]
        XCTAssertTrue(verdict.waitForExistence(timeout: 6))
        XCTAssertEqual(
            verdict.value as? String,
            "В записях есть белок, углеводы с клетчаткой, ненасыщенные жиры, овощи и фрукты.")
        XCTAssertTrue((app.buttons["Жиры"].value as? String ?? "").contains("оливковое масло"))
        capture("Day")
    }

    /// The simulator has no camera, so the person's own photos come through the gallery.
    /// `CHEWY_STORY_PICK` stands in for the system gallery, which a test cannot drive.
    @MainActor func testOwnPhotosAreStoredShownAndLimited() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Время суток")
        tap("День")
        tap("Добавить еду")
        XCTAssertTrue(app.staticTexts["Камера недоступна"].waitForExistence(timeout: 6))
        tap("Выбрать из галереи")
        let receipt = app.staticTexts["+11 монет за запись"]
        XCTAssertTrue(receipt.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Чуви радуется. Ура, ты здесь!"].exists)
        capture("Первое фото: награда и радость Чуви")
        // A replaced photo takes the place of the old one: the entry stays at one photo.
        tap("Действия со снимком")
        tap("Заменить из галереи")
        XCTAssertTrue(receipt.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Сохранить и разобрать"].exists, "back on the page of the entry")
        XCTAssertFalse(app.buttons["Фото 2 из 2"].exists)
        for count in 2...6 {
            tap("Ещё из галереи")
            XCTAssertTrue(app.buttons["Фото \(count) из \(count)"].waitForExistence(timeout: 8))
        }
        XCTAssertTrue(app.staticTexts["В одной записи до 6 снимков."].exists)
        XCTAssertFalse(app.buttons["Ещё из галереи"].exists)
        XCTAssertFalse(app.buttons["Галерея"].exists)
        capture("Six own photos")
        tap("Действия со снимком")
        tap("Убрать фото")
        XCTAssertTrue(app.buttons["Ещё из галереи"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["В одной записи до 6 снимков."].exists)
        tap("Сохранить и разобрать")

        // The demo analysis knows the example dishes only.
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Готово · нужны детали"))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 10))
        XCTAssertTrue(ready.label.contains("Блюдо"))
        app.terminate()
        app.launch()
        tap("Открыть дневник еды за сегодня")
        let meal = app.buttons
            .containing(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Блюдо", "5 фото")).firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        capture("Own photos in the journal")
        meal.tap()
        XCTAssertTrue(app.staticTexts["Нужны детали. Укажи ингредиенты, чтобы разобрать блюдо."].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Неясно: состав блюда"].exists)
        capture("Own photo result")
        tap("Открыть снимок блюда")
        XCTAssertTrue(app.buttons["Фото 5"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Фото 1"].isSelected)
        XCTAssertFalse(app.buttons["Фото 6"].exists)
        capture("Own photo album")
        tap("К записи")

        // A dish nobody has named can be corrected without a name.
        tap("Уточнить состав")
        let send = app.buttons["Отправить уточнение"]
        XCTAssertTrue(send.waitForExistence(timeout: 6))
        XCTAssertTrue(send.isEnabled)
        capture("Correction of an own photo")
        send.tap()
        XCTAssertTrue(app.staticTexts["Нужны детали. Укажи ингредиенты, чтобы разобрать блюдо."].waitForExistence(timeout: 10))
        tap("Удалить запись")
        tap("Удалить")
        // Deleting returns to the journal of the day.
        XCTAssertTrue(app.staticTexts["Пока нет записей"].waitForExistence(timeout: 6))
    }

    @MainActor func testIntroductionShowsAnExampleAndOpensTheCamp() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
        XCTAssertTrue(app.staticTexts["Привет, я Чуви!"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["Добавить еду"].exists)
        capture("Intro welcome")
        // Straight to the camp, and the introduction again at the next launch that asks for it.
        tap("Сразу в лагерь")
        XCTAssertTrue(app.buttons["Добавить еду"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Привет, я Чуви!"].waitForExistence(timeout: 8))

        tap("Попробовать на примере")
        XCTAssertTrue(app.staticTexts["Коснись нута"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Выбери продукт и посмотри, что изменится в лагере."].exists)
        capture("Intro example")
        tap("Нут")
        XCTAssertTrue(app.staticTexts["Нут и палатка"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Нут"].isSelected)
        XCTAssertFalse(app.buttons["Гарнир"].isSelected)
        XCTAssertTrue(app.staticTexts["В нуте есть белок. Он помогает мне ставить палатку."].exists)
        capture("Intro chickpeas")
        tap("Гарнир")
        XCTAssertTrue(app.staticTexts["Гарнир и костёр"].waitForExistence(timeout: 6))
        capture("Intro grains")
        tap("Овощи")
        XCTAssertTrue(app.staticTexts["Овощи и ромашки"].waitForExistence(timeout: 6))
        capture("Intro vegetables")

        // Closed in the middle: the example goes on from the same product.
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_INTRO"] = nil
        app.launch()
        XCTAssertTrue(app.staticTexts["Овощи и ромашки"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Овощи"].isSelected)
        tap("Назад")
        XCTAssertTrue(app.staticTexts["Привет, я Чуви!"].waitForExistence(timeout: 6))
        tap("Попробовать на примере")
        tap("В свой лагерь")

        // The example left nothing in the person's own camp.
        XCTAssertTrue(app.buttons["Добавить еду"].waitForExistence(timeout: 6))
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(app.staticTexts["Пока нет записей"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Добавить еду"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["Привет, я Чуви!"].exists)
    }

    /// The app asks a running `server/` with the mock provider instead of the demo. Skipped without its address:
    /// `TEST_RUNNER_CHEWY_ANALYSIS_SERVER=http://127.0.0.1:8787 xcodebuild test …`
    @MainActor func testOwnPhotoIsAnalysedByTheLocalServer() throws {
        guard let server = ProcessInfo.processInfo.environment["CHEWY_ANALYSIS_SERVER"] else {
            throw XCTSkip("The address of the analysis server is not given.")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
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
        tap("Добавить еду")
        tap("Выбрать из галереи")
        XCTAssertTrue(app.staticTexts["+11 монет за запись"].waitForExistence(timeout: 8))
        tap("Сохранить и разобрать")
        // The server keeps the job, so the answer finds the meal after the app was closed.
        app.terminate()
        app.launch()
        let ready = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Готово · нужны детали"))
            .firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 15))
        ready.tap()
        XCTAssertTrue(app.staticTexts["Нужны детали. Укажи ингредиенты, чтобы разобрать блюдо."].waitForExistence(timeout: 6))
        // The words of the server's mock, not of the demo.
        let unknown = app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "mock не распознаёт"))
        XCTAssertTrue(unknown.firstMatch.exists)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Answer of the local server"
        attachment.lifetime = .keepAlways
        add(attachment)
        tap("Удалить запись")
        tap("Удалить")
        tap("Открыть дневник еды за сегодня")
        XCTAssertTrue(app.staticTexts["Пока нет записей"].waitForExistence(timeout: 6))
    }

    /// At a stop, a tap on a built piece sends Chewy to its activity and a tap on him brings him back, as
    /// the story «Путешествие · Живой лагерь»; a piece not built for its activity takes no tap.
    @MainActor func testTappingAPieceSendsChewyToIt() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["CHEWY_TEST_SESSION": UUID().uuidString, "CHEWY_STORY_STAGE": "0"]
        app.launch()
        XCTAssertTrue(app.buttons["Поливает грядку"].waitForExistence(timeout: 8), "the garden can always be watered")
        XCTAssertFalse(app.buttons["Греет руки"].exists, "an unlit fire takes no tap")
        XCTAssertFalse(app.buttons["Проверяет припасы"].exists, "empty supplies take no tap")
        app.terminate()

        app.launchEnvironment["CHEWY_STORY_STAGE"] = "2"
        app.launch()
        // In the morning the routine never goes to the fire by itself, yet a tap may send him there.
        let phase = app.buttons["Время суток"]
        XCTAssertTrue(phase.waitForExistence(timeout: 8))
        phase.tap()
        let morning = app.buttons["Утро"]
        XCTAssertTrue(morning.waitForExistence(timeout: 4))
        morning.tap()
        let fire = app.buttons["Греет руки"]
        XCTAssertTrue(fire.waitForExistence(timeout: 8))
        XCTAssertFalse(fire.isSelected)
        fire.tap()
        let selected = NSPredicate(format: "isSelected == true")
        wait(for: [expectation(for: selected, evaluatedWith: fire)], timeout: 3)
        let chewy = app.buttons["На поляне"]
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
        let app = XCUIApplication()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        func tap(_ label: String) {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 6), label)
            button.tap()
        }
        tap("Добавить еду")
        tap("Галерея")
        tap("Выбрать фото: Завтрак")
        tap("Выбрать фото: Обед")
        XCTAssertTrue(app.buttons["Выбрать фото: Обед"].isSelected, "a tall photo below must not take the tap")
        XCTAssertFalse(app.buttons["Выбрать фото: Ужин"].isSelected)
        tap("Добавить фото · 2")
        // The portion is one of three bowls on the page of the entry.
        tap("Порция: большая")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["11 монет"].waitForExistence(timeout: 6))
        tap("Добавить еду")
        XCTAssertTrue(app.buttons["Фото 2 из 2"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Порция: большая"].isSelected, "the entry comes back as it was left")
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Continued entry"
        screen.lifetime = .keepAlways
        add(screen)
        tap("Сохранить и разобрать")
        let meal = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Овсянка с ягодами")).firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["11 монет"].exists, "one reward for one meal")
        meal.tap()
        XCTAssertTrue(app.buttons["Подробнее о разборе"].waitForExistence(timeout: 8))
        tap("В лагерь")

        // Leaving on purpose drops the photos.
        tap("Добавить еду")
        tap("Снять блюдо")
        tap("Назад")
        tap("Выйти")
        tap("Добавить еду")
        XCTAssertTrue(app.buttons["Снять блюдо"].waitForExistence(timeout: 6))
    }

    @MainActor func testFindingIsSavedAndCanBeWorn() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CHEWY_TEST_SESSION"] = UUID().uuidString
        app.launch()
        app.buttons["Путь"].tap()
        app.buttons["Исследовать рядом"].tap()
        app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Тихий берег")).firstMatch.tap()
        app.terminate()
        app.launchEnvironment["CHEWY_STORY_ACTIVITY_TOTAL"] = "2000"
        app.launch()
        let discovery = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Посмотреть находки"))
            .firstMatch
        XCTAssertTrue(discovery.waitForExistence(timeout: 5))
        discovery.tap()
        XCTAssertTrue(app.staticTexts["Панама у берега"].firstMatch.exists)
        app.buttons["Примерить"].tap()
        app.buttons["Надеть"].tap()
        XCTAssertTrue(app.buttons["Снять головной убор"].exists)
        app.terminate()
        app.launch()
        app.buttons["Рюкзак"].tap()
        app.buttons["Находки"].tap()
        XCTAssertTrue(app.buttons["Снять головной убор"].waitForExistence(timeout: 5))
    }
}
