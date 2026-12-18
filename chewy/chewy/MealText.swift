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
    var assessment: StoryDesign.Assessment { StoryDesign.current.assessment(of: evidence) }
}

extension [String] {
    /// «брокколи, голубика и ещё 3» for a small card.
    var shortList: String {
        count > 3 ? prefix(2).joined(separator: ", ") + " и ещё \(count - 2)" : joined(separator: ", ")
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
        case nil: isNew ? "Разбор готов" : "Разбор просмотрен"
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
