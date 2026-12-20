import Foundation

/// What Chewy does by himself at a stop, as `camp-routine.js` and `useCampRoutine.js` decide it in
/// the story «Путешествие · Живой лагерь». A routine only uses what is already built: it never grants
/// progress. `chewyTests/RoutineCases.json` keeps both sides the same.
nonisolated enum CampRoutine {
    /// The stage of each piece the routine looks at.
    struct Stages: Equatable, Sendable, Decodable {
        var shelter = 0
        var fire = 0
        var supplies = 0
        var garden = 0
    }

    /// What Chewy may do in a phase of the day, in the order he does it.
    static func activities(phase: String, stages: Stages, shelter: String) -> [String] {
        let ready = stages.shelter == 2
        let fire = stages.fire > 0
        let stocked = stages.supplies > 0
        let grown = stages.garden == 2
        let rest: String? =
            ready ? (shelter == "hammock" ? "rest" : shelter == "tent" ? (phase == "night" ? "sleep" : "peek") : nil) : nil
        let options: [String?]
        switch phase {
        case "morning": options = ["water", stocked ? "stock" : nil, "pet", rest]
        case "day": options = ["pet", grown ? nil : "water", stocked ? "stock" : nil, rest, grown ? "water" : nil]
        case "evening": options = [fire ? "warm" : nil, "pet", stocked ? "stock" : nil, rest]
        default: options = [fire ? "warm" : nil, rest, "pet"]
        }
        return options.compactMap { $0 }
    }

    /// The activity after `previous`, or the first one.
    static func next(phase: String, stages: Stages, shelter: String, after previous: String?) -> String? {
        let options = activities(phase: phase, stages: stages, shelter: shelter)
        guard !options.isEmpty else { return nil }
        let index = previous.flatMap { options.firstIndex(of: $0) } ?? -1
        return options[(index + 1) % options.count]
    }

    // Seconds, as useCampRoutine.js waits them: before the first activity, between two, and how long
    // one lasts; a meal's joy lasts `celebration`.
    static let first = 8.5
    static let between = 14.0
    static let activity = 6.2
    static let sleep = 15.0
    static let rest = 10.5
    static let celebration = 2.6

    static func length(of activity: String) -> Double {
        activity == "sleep" ? sleep : activity == "rest" ? rest : self.activity
    }
}
