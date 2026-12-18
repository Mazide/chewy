import Foundation
import Testing

@testable import chewy

struct RewardRuleTests {
    private func reward(_ day: String, days: [String], multiplier: Int) -> Reward {
        RewardRules.reward(for: UUID(), on: day, days: days, multiplier: multiplier)
    }

    @Test func multiplierGrowsOncePerDay() {
        #expect(reward("2026-12-01", days: [], multiplier: 10).coins == 11)
        #expect(reward("2026-12-01", days: ["2026-12-01"], multiplier: 11).coins == 11)
        #expect(reward("2026-12-02", days: ["2026-12-01"], multiplier: 11).coins == 12)
    }
    @Test func multiplierStopsAtTheMaximum() {
        #expect(reward("2026-12-31", days: ["2026-12-30"], multiplier: 20).coins == 20)
    }
    /// Two full days without food are free. Every later one takes a tenth, but never below ×1.
    @Test(arguments: [
        ("2026-12-11", 15), ("2026-12-13", 15), ("2026-12-14", 14), ("2026-12-18", 10), ("2027-02-01", 10),
    ]) func multiplierFallsAfterABreak(day: String, expected: Int) {
        #expect(RewardRules.multiplier(15, lastDay: "2026-12-10", on: day) == expected)
    }
    /// Flying west can bring the previous date back.
    @Test func earlierDayKeepsTheMultiplier() {
        #expect(RewardRules.multiplier(15, lastDay: "2026-12-10", on: "2026-12-09") == 15)
    }
}

struct CampCalendarTests {
    @Test func countsCalendarDays() {
        #expect(CampCalendar.days(from: "2026-12-31", to: "2027-01-01") == 1)
        #expect(CampCalendar.days(from: "2026-03-28", to: "2026-03-30") == 2)
        #expect(CampCalendar.days(from: "2026-10-24", to: "2026-10-26") == 2)
    }
    @Test func keyIsTheLocalDate() {
        #expect(CampCalendar.key(moment(5, 0, 0)) == "2026-12-05")
        #expect(CampCalendar.key(moment(5, 23, 59)) == "2026-12-05")
        #expect(CampCalendar.date("2026-12-05") == moment(5, 0))
    }
}

struct HeroRuleTests {
    private func state(_ hour: Int, photo: TimeInterval?, returning: Bool = false) -> HeroState {
        HeroRules.state(
            hour: hour, now: moment(5), lastPhotoAt: photo.map { moment(5).addingTimeInterval(-$0) },
            returning: returning)
    }
    @Test func nightGoesFirst() {
        #expect(state(23, photo: 5, returning: true) == .sleeping)
        #expect(state(5, photo: nil) == .sleeping)
        #expect(state(6, photo: nil) == .idle)
        #expect(state(21, photo: nil) == .sleeping)
    }
    @Test func photoMakesHappyForAMinute() {
        #expect(state(12, photo: 59, returning: true) == .happy)
        #expect(state(12, photo: 60, returning: true) == .returning)
        #expect(state(12, photo: 60) == .idle)
    }
    @Test func welcomesBackAfterSixHours() {
        #expect(!HeroRules.isReturning(lastSeenAt: nil, now: moment(5)))
        #expect(!HeroRules.isReturning(lastSeenAt: moment(5, 6, 1), now: moment(5)))
        #expect(HeroRules.isReturning(lastSeenAt: moment(5, 6), now: moment(5)))
    }
}
