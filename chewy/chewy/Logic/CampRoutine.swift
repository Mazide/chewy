import CoreGraphics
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

nonisolated extension CampRoutine {
    /// Where the routine stands: the activity it shows, if any, and the last one it chose.
    struct Clock: Equatable, Sendable {
        var activity: String?
        var last: String?
        /// Seconds to the next change: an activity ends, or the next one starts.
        var wait: Double { activity.map(CampRoutine.length(of:)) ?? (last == nil ? CampRoutine.first : CampRoutine.between) }
        func advanced(phase: String, stages: Stages, shelter: String) -> Clock {
            if activity != nil { return Clock(activity: nil, last: last) }
            let next = CampRoutine.next(phase: phase, stages: stages, shelter: shelter, after: last)
            return Clock(activity: next, last: next ?? last)
        }
    }
    /// A tap on a piece asks Chewy for its activity at any time of day, but, as the routine, only for what
    /// is built: `chosenActivity` in `camp-routine.js`. Pieces: garden, fire, supplies, shelter, pet.
    static func chosen(_ piece: String, phase: String, stages: Stages, shelter: String) -> String? {
        switch piece {
        case "garden": return "water"
        case "pet": return "pet"
        case "fire": return stages.fire > 0 ? "warm" : nil
        case "supplies": return stages.supplies > 0 ? "stock" : nil
        case "shelter":
            guard stages.shelter == 2 else { return nil }
            return shelter == "hammock" ? "rest" : shelter == "tent" ? (phase == "night" ? "sleep" : "peek") : nil
        default: return nil
        }
    }
    /// Inside his tent or hammock Chewy is drawn in the shelter, not on the clearing.
    static func inShelter(_ action: String) -> Bool { ["peek", "sleep", "rest"].contains(action) }
}

/// Chewy goes from one place to the next as `useCampTravel.js` moves him: in steps of a third of his
/// width, eased, growing or shrinking to his new size, fading into the shelter or out of it.
nonisolated struct CampTravel: Equatable, Sendable {
    let from, to: CGRect
    let start: Date
    /// He goes into the shelter, or comes out of it.
    let entering, fromDoor: Bool

    /// From his feet to his goal's: the middles across, the bottoms down.
    var shift: CGSize { CGSize(width: from.midX - to.midX, height: from.maxY - to.maxY) }
    var steps: Int { max(2, Int((hypot(shift.width, shift.height) / (to.width * 0.32)).rounded(.up))) }
    var duration: Double { min(2.25, 0.43 + Double(steps) * 0.255) }

    /// The share of the time gone.
    func time(at date: Date) -> Double { min(max(date.timeIntervalSince(start) / duration, 0), 1) }
    /// How far from his goal he is drawn, how large, and how visible, at a moment.
    func look(at date: Date) -> (offset: CGSize, scale: CGFloat, opacity: Double) {
        let t = time(at: date)
        let left = 1 - t * t * (3 - 2 * t)
        let scale = 1 + left * (from.width / to.width - 1)
        let opacity = entering ? min(1, (1 - t) * 6) : fromDoor ? min(1, t * 6) : 1
        return (CGSize(width: shift.width * left, height: shift.height * left), scale, opacity)
    }
    /// Where he is drawn at a moment, grown round his goal's middle: an interrupted walk starts there.
    func room(at date: Date) -> CGRect {
        let look = look(at: date)
        let width = to.width * look.scale
        let height = to.height * look.scale
        return CGRect(
            x: to.midX + look.offset.width - width / 2, y: to.midY + look.offset.height - height / 2, width: width,
            height: height)
    }
}
