import Foundation

/// Every tuning number of the game. Storybook keeps the same values in `demo-config.js`;
/// the cases in `chewyTests/MealRuleCases.json` check that both agree.
nonisolated enum GameConfig {
    // Contribution of one meal to one food direction. Never shown to the person.
    static let firstProduct = 30.0
    static let nextProduct = 10.0
    static let mealLimit = 50.0
    static func portionFactor(_ portion: Portion) -> Double {
        switch portion {
        case .small: 0.75
        case .regular: 1
        case .large: 1.25
        }
    }
    /// Day totals that open camp stages 1 and 2.
    static let stageBoundaries = [25.0, 65.0]

    /// Photos of one meal. The analysis takes no more in one request.
    static let mealPhotos = 6

    // Coins. Multipliers are kept in tenths: 11 means ×1.1.
    static let mealCoins = 10
    static let baseMultiplier = 10
    static let maxMultiplier = 20
    static let multiplierStep = 1
    /// Full days without food that do not lower the multiplier.
    static let graceDays = 2
    static let multiplierDecay = 1

    // Hero.
    static let happyTime: TimeInterval = 60
    static let returnTime: TimeInterval = 6 * 60 * 60

    // Reminder.
    /// Its time until the person picks another, in minutes after midnight. Storybook has the same in `demo-session.js`.
    static let reminderTime = 18 * 60
    /// How many days ahead reminders are planned. Every visit plans them anew.
    static let reminderDays = 7

    /// Activity that opens one route nearby, in steps or their equivalent.
    static let discoveryProgress = 2000
}
