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

/// The same cases check Storybook in `prototype/src/core/hero-state.test.mjs`.
struct HeroRuleTests {
    private struct Cases: Decodable {
        struct Words: Decodable, Equatable { let label, text: String }
        struct Mood: Decodable {
            let hour: Int
            let sincePhoto: TimeInterval?
            let returning: Bool
            let state: String
        }
        struct Return: Decodable {
            let away: TimeInterval?
            let returning: Bool
        }
        let words: [String: Words]
        let states: [Mood]
        let returns: [Return]
    }
    private static let cases = try! JSONDecoder().decode(Cases.self, from: fixture("HeroCases"))
    private let now = moment(5)

    @Test func nightGoesFirstThenAFreshPhotoThenAReturn() {
        #expect(Self.cases.states.count >= 10)
        for item in Self.cases.states {
            let state = HeroRules.state(
                hour: item.hour, now: now, lastPhotoAt: item.sincePhoto.map { now.addingTimeInterval(-$0) },
                returning: item.returning)
            #expect(state.rawValue == item.state, "hour \(item.hour), photo \(item.sincePhoto ?? .nan) s ago")
        }
    }
    @Test func welcomesBackAfterALongBreakOnly() {
        for item in Self.cases.returns {
            let last = item.away.map { now.addingTimeInterval(-$0) }
            #expect(HeroRules.isReturning(lastSeenAt: last, now: now) == item.returning, "away \(item.away ?? .nan) s")
        }
    }
    @Test(.russian) func wordsAreTheSameAsInStorybook() {
        let words = Dictionary(
            uniqueKeysWithValues: HeroState.allCases.map {
                ($0.rawValue, Cases.Words(label: $0.label, text: $0.text))
            })
        #expect(words == Self.cases.words)
    }
}
