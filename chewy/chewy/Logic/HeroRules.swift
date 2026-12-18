import Foundation

nonisolated enum HeroState: String, CaseIterable, Sendable { case idle, happy, sleeping, returning }

/// Food never changes the hero for the worse: the state depends on time and photos, not on composition.
nonisolated enum HeroRules {
    static func isNight(hour: Int) -> Bool { hour < 6 || hour >= 21 }

    static func state(hour: Int, now: Date, lastPhotoAt: Date?, returning: Bool) -> HeroState {
        if isNight(hour: hour) { return .sleeping }
        if let lastPhotoAt, (0..<GameConfig.happyTime).contains(now.timeIntervalSince(lastPhotoAt)) { return .happy }
        return returning ? .returning : .idle
    }

    static func isReturning(lastSeenAt: Date?, now: Date) -> Bool {
        guard let lastSeenAt else { return false }
        return now.timeIntervalSince(lastSeenAt) >= GameConfig.returnTime
    }
}
