import Foundation

/// Coins for the first photo of one meal. A meal is rewarded once, whatever its analysis says.
nonisolated struct Reward: Codable, Equatable, Sendable {
    let meal: UUID
    let day: String
    let coins: Int
    let multiplierTenths: Int
}

nonisolated enum RewardRules {
    /// The first photo of a new day raises the multiplier before the coins are counted.
    static func reward(for meal: UUID, on day: String, days: [String], multiplier saved: Int) -> Reward {
        let step = days.contains(day) ? 0 : GameConfig.multiplierStep
        let current = multiplier(saved, lastDay: days.max(), on: day)
        let tenths = min(GameConfig.maxMultiplier, current + step)
        return Reward(meal: meal, day: day, coins: GameConfig.mealCoins * tenths / 10, multiplierTenths: tenths)
    }

    /// Saved multiplier after the days that passed without food.
    static func multiplier(_ saved: Int, lastDay: String?, on day: String) -> Int {
        guard let lastDay else { return GameConfig.baseMultiplier }
        let missed = max(0, CampCalendar.days(from: lastDay, to: day) - 1)
        let decay = max(0, missed - GameConfig.graceDays) * GameConfig.multiplierDecay
        return max(GameConfig.baseMultiplier, saved - decay)
    }
}
