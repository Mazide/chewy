import Foundation

// Words the screens show about a meal.

extension Portion {
    var name: String {
        switch self {
        case .small: "Небольшая"
        case .regular: "Обычная"
        case .large: "Большая"
        }
    }
}

extension MealInput {
    /// Example whose photo stands for the meal.
    var cover: String { photos.first?.demoKey ?? "meal" }
    /// Example photos know their dish before the analysis names it.
    var title: String { name.isEmpty ? StoryDesign.current.dish(cover).name : name }
}

extension AcceptedResult {
    var title: String { input.name.isEmpty && !evidence.dishName.isEmpty ? evidence.dishName : input.title }
    var summary: MealRules.Summary { MealRules.summary(of: evidence) }
}

extension [String] {
    /// «брокколи, голубика и ещё 3» for a small card.
    var shortList: String {
        count > 3 ? prefix(2).joined(separator: ", ") + " и ещё \(count - 2)" : joined(separator: ", ")
    }
}

extension MealRules.Headline {
    var title: String {
        switch self {
        case .varied: "Разные группы вместе"
        case .contributes: "Есть вклад"
        case .noted: "Еда записана"
        case .partial: "Состав понятен частично"
        case .needsDetails: "Нужны детали"
        }
    }
    var hint: String? {
        switch self {
        case .partial: "Остальные ингредиенты можно уточнить."
        case .needsDetails: "Укажи ингредиенты, чтобы разобрать блюдо."
        case .varied, .contributes, .noted: nil
        }
    }
}

extension MealRules.Summary {
    /// The lists that have products, with their captions.
    var lists: [(caption: String, products: [String])] {
        [("На фото", seen), ("С твоих слов", named), ("Неясно", unclear)].filter { !$0.1.isEmpty }
    }
}

extension Direction {
    var name: String {
        switch self {
        case .protein: "белок"
        case .fiberRichCarbs: "углеводы с клетчаткой"
        case .unsaturatedFats: "ненасыщенные жиры"
        case .vegetablesFruit: "овощи и фрукты"
        }
    }
}

extension MealRules.DayVerdict {
    var title: String {
        switch key {
        case .unclear: "Есть что уточнить"
        case .vegetables: "Можно добавить овощи"
        case .varied: "Разные группы на месте"
        case .building: "День складывается"
        }
    }
    var text: String {
        switch key {
        case .unclear: "Часть состава ещё неизвестна. Уточнения помогут собрать картину дня."
        case .vegetables: "К следующему обеду можно добавить салат или овощной гарнир."
        case .varied: "В записях есть \(directions.map(\.name).joined(separator: ", "))."
        case .building: "Первые продукты уже в дневнике. Остальные записи помогут увидеть сочетание групп."
        }
    }
}

extension Contribution.Share {
    /// «Брокколи, морковь, кабачок»
    var sourceList: String {
        let list = sources.joined(separator: ", ")
        return list.prefix(1).uppercased() + list.dropFirst()
    }
}

extension Submission {
    var issue: (title: String, message: String)? {
        switch state {
        case .waitingToSend(offline: true):
            ("Нет связи", "Снимки сохранены. Отправим их сами, когда появится связь.")
        case .waitingToSend(offline: false), .analyzing: nil
        case .failed(.error):
            ("Не получилось разобрать", "Во время разбора произошёл сбой. Можно повторить с теми же снимками.")
        case .failed(.timeout): ("Ответ пока не пришёл", "Разбор не ответил вовремя. Можно попробовать ещё раз.")
        case .notFood:
            (
                "Не удалось узнать еду",
                "На этих снимках пока не получилось распознать еду. Добавь детали или замени фото."
            )
        }
    }
}

extension Meal {
    var title: String { pending?.input.title ?? accepted?.title ?? input.title }
    var issue: (title: String, message: String)? { pending?.issue }
    /// Unrecognised photos need a correction. Other problems can be repeated as they are.
    var canRetry: Bool { pending?.hasProblem == true && pending?.state != .notFood }
    var status: String {
        switch pending?.state {
        case .waitingToSend(offline: true): "Ждёт связи"
        case .waitingToSend(offline: false), .analyzing: accepted == nil ? "Разбираем еду" : "Уточняем запись"
        case .failed: accepted == nil ? "Разбор ждёт повтора" : "Уточнение ждёт повтора"
        case .notFood: "Нужны детали"
        case nil:
            switch accepted?.summary.headline {
            case .partial: isNew ? "Готов частичный разбор" : "Частичный разбор просмотрен"
            case .needsDetails: isNew ? "Готово · нужны детали" : "Просмотрен · нужны детали"
            default: isNew ? "Разбор готов" : "Разбор просмотрен"
            }
        }
    }
    /// The clock of the place where the photo was taken, like the day of the meal.
    var time: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        let parts = calendar.dateComponents([.hour, .minute], from: firstPhotoAt)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    var meta: String { time + " · \(input.photos.count) фото" }
}
