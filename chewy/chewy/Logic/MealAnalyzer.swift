import Foundation

nonisolated enum AnalysisReply: Equatable, Sendable {
    case working
    case finished(Evidence)
    case failed(Submission.Failure)
}

/// The analysis has the request and will never take it. Sending the same again changes nothing.
nonisolated struct AnalysisRejected: Error, Equatable, Sendable {
    let code: String
}

/// The analysis has done all it does in one day. The same request is welcome after this moment.
nonisolated struct AnalysisPostponed: Error, Equatable, Sendable {
    let until: Date
}

/// Where meals are analysed. The session does not know whether a demo or a server answers.
nonisolated protocol MealAnalyzer: Sendable {
    /// Meals leave the phone for this analysis, so the person is asked first.
    var isAway: Bool { get }
    /// The name this phone sends under, for an analysis that asks for one. Throws while the phone does not show it.
    func sender() throws -> String?
    /// Starts an analysis and returns its job. The same request always gets the same job.
    /// `AnalysisRejected` means that the request is refused for good, `AnalysisPostponed` that it is refused
    /// for today. Any other error means that it was not delivered; the session sends it again later.
    /// When its task is cancelled, nothing more of the meal may leave.
    func send(_ request: Submission, for meal: Meal) async throws -> String
    /// Throwing means that the job could not be reached now; it keeps its state.
    func reply(to request: Submission, job: String) async throws -> AnalysisReply
    /// Stops a job nobody waits for any more.
    /// Throwing means that the analysis was not told; the session tells it again later.
    func cancel(job: String) async throws
    /// Removes a meal with its photos and answers from the analysis. Throwing as for `cancel`.
    func forget(meal: UUID) async throws
    /// Removes everything that was ever sent under these names and from this phone. Throwing as for `cancel`.
    func forgetEverything(from senders: [String]) async throws
}
nonisolated extension MealAnalyzer {
    func sender() throws -> String? { nil }
}

/// For a Release build that was given no server. Meals wait as they do without a network:
/// no example answers in the place of an analysis.
nonisolated struct NoAnalyzer: MealAnalyzer {
    let isAway = false
    func send(_ request: Submission, for meal: Meal) async throws -> String { throw URLError(.cannotFindHost) }
    func reply(to request: Submission, job: String) async throws -> AnalysisReply { throw URLError(.cannotFindHost) }
    func cancel(job: String) async throws {}
    func forget(meal: UUID) async throws {}
    func forgetEverything(from senders: [String]) async throws {}
}

nonisolated enum DemoReply: String, Codable, Sendable { case success, uncertain, offline, error, timeout, notFood }

/// Authored answers for the bundled example photos. It remembers nothing: the job says
/// what to answer and when, so a request survives a relaunch like a real one.
nonisolated struct DemoAnalyzer: MealAnalyzer {
    let isAway = false
    var delay: TimeInterval = 2
    /// Answer to new requests. Another try after a problem always succeeds.
    var firstReply = DemoReply.success

    func send(_ request: Submission, for meal: Meal) async throws -> String {
        let reply = request.attempt == 1 ? firstReply : .success
        guard reply != .offline else { throw URLError(.notConnectedToInternet) }
        return "\(reply.rawValue)/\(Date.now.addingTimeInterval(delay).timeIntervalSinceReferenceDate)"
    }

    func reply(to request: Submission, job: String) async throws -> AnalysisReply {
        let parts = job.split(separator: "/")
        guard parts.count == 2, let reply = DemoReply(rawValue: String(parts[0])), let due = Double(parts[1])
        else { return .failed(.error) }
        guard Date.now.timeIntervalSinceReferenceDate >= due else { return .working }
        switch reply {
        case .success: return .finished(Self.evidence(for: request.input))
        case .uncertain: return .finished(Self.evidence(for: request.input, partial: true))
        case .notFood: return .finished(Self.unrecognized(.nonFood))
        case .timeout: return .failed(.timeout)
        case .error, .offline: return .failed(.error)
        }
    }

    // The demo keeps nothing, so there is nothing to stop or to remove.
    func cancel(job: String) async throws {}
    func forget(meal: UUID) async throws {}
    func forgetEverything(from senders: [String]) async throws {}

    /// Only an unchanged dish keeps the products of its example photo.
    /// The demo sees nothing on the person's own photos.
    static func evidence(for input: MealInput, partial: Bool = false) -> Evidence {
        guard let key = input.photos.first?.demoKey else { return unrecognized(.insufficient) }
        let dish = StoryDesign.current.dish(key)
        let note = input.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let oil = dish.key == "meal" && same(note, as: { .localized("With olive oil") })
        guard input.name.isEmpty || same(input.name, as: { dish.name }),
            note.isEmpty || same(note, as: { .localized("Sauce on the side") }) || oil
        else { return unrecognized(.insufficient) }

        let photos = input.photos.filter { $0.demoKey == dish.key }.map(\.id.uuidString)
        var components = dish.components.map {
            Evidence.Component(
                label: $0.label, directions: $0.directions, photoIds: photos, source: .image, certainty: $0.certainty)
        }
        if oil {
            components.append(
                .init(
                    label: .localized("olive oil"), directions: [.unsaturatedFats], photoIds: [], source: .user,
                    certainty: .clear))
        }
        if partial {
            components.append(
                .init(
                    label: .localized("dressing"), directions: [.unsaturatedFats], photoIds: photos, source: .image,
                    certainty: .uncertain))
        }
        let presence = Direction.allCases.map { direction in
            let found = components.filter { $0.directions.contains(direction) }
            let clear = found.contains { $0.certainty == .clear }
            return (direction, clear ? Evidence.Presence.present : found.isEmpty ? .notObserved : .unknown)
        }
        return Evidence(
            schemaVersion: 1, outcome: .food, dishName: dish.name, components: components,
            unknowns: components.filter { $0.certainty == .uncertain }.map(\.label),
            assessment: .init(directions: .init(uniqueKeysWithValues: presence)), provenance: provenance)
    }

    /// A camp outlives a change of the language, so the demo knows its words in both.
    private static func same(_ text: String, as words: () -> String) -> Bool {
        ["en", "ru"].contains { Language.$locale.withValue(Locale(identifier: $0), operation: words) == text }
    }
    private static func unrecognized(_ outcome: Evidence.Outcome) -> Evidence {
        Evidence(
            schemaVersion: 1, outcome: outcome, dishName: "", components: [],
            unknowns: [.localized("what’s in the dish")],
            assessment: .init(directions: .init(uniqueKeysWithValues: Direction.allCases.map { ($0, .unknown) })),
            provenance: provenance)
    }
    private static let provenance = Evidence.Provenance(
        provider: "demo", model: "storybook", promptVersion: "demo", rulesVersion: "demo")
}
