import Foundation

/// What changed in version 5 of the save.
nonisolated extension CampSave {
    /// The shop used to sell the hats of the walks nearby, and a bought one could not be worn.
    /// What was paid for is a find now.
    mutating func keepBoughtHats() {
        for route in CampExploration.routes where owned.contains("hat-" + CampExploration.item(route).asset) {
            var walks = exploration ?? CampExploration()
            guard !walks.found.contains(route) else { continue }
            walks.progress[route] = GameConfig.discoveryProgress
            walks.found.append(route)
            walks.seen.append(route)
            exploration = walks
        }
    }

    /// Some choices were named by the Russian words the app showed.
    /// They get the IDs they have now. Anything else in their place stays as it is.
    mutating func nameByID() {
        lighting = lighting.map { ["Утро": "morning", "День": "day", "Вечер": "evening", "Ночь": "night"][$0] ?? $0 }
        route = route.map(Self.walk)
        if let old = exploration {
            var walks = old
            walks.progress = Dictionary(old.progress.map { (Self.walk($0), $1) }, uniquingKeysWith: max)
            walks.origins = Dictionary(old.origins.map { (Self.walk($0), $1) }, uniquingKeysWith: min)
            walks.found = old.found.map(Self.walk)
            walks.seen = old.seen.map(Self.walk)
            walks.equipped = old.equipped.map(Self.walk)
            exploration = walks
        }
        for (field, words) in Self.olderLook {
            guard let word = mirror.removeValue(forKey: words.field) else { continue }
            // A look saved later in the same camp has the new names already, and they win.
            if mirror[field] == nil { mirror[field] = words.options[word] }
        }
    }

    private static func walk(_ name: String) -> String {
        ["Тихий берег": "quiet-shore", "Сосновая тропа": "pine-trail"][name] ?? name
    }
    private static let olderLook: [String: (field: String, options: [String: String])] = [
        "base": ("Пол", ["Мальчик": "boy", "Девочка": "girl"]),
        "skin": (
            "Оттенок кожи",
            ["Светлый": "light", "Персиковый": "peach", "Бронзовый": "bronze", "Коричневый": "brown", "Тёмный": "deep"]
        ),
        "hair": ("Причёска", ["Короткие": "short", "Каре": "bob", "Кудри": "curls"]),
        "shirt": (
            "Рубашка", ["Молочный": "cream", "Шалфей": "sage", "Глина": "clay", "Туман": "blue", "Вереск": "rose"]
        ),
        "trousers": (
            "Брюки", ["Синий": "blue", "Каштан": "brown", "Мох": "moss", "Графит": "slate", "Песок": "sand"]
        ),
    ]
}
