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

/// Where meals are analysed. The session does not know whether a demo or a server answers.
nonisolated protocol MealAnalyzer: Sendable {
    /// Starts an analysis and returns its job. The same request always gets the same job.
    /// `AnalysisRejected` means that the request is refused for good. Any other error means
    /// that it was not delivered; the session sends it again later.
    func send(_ request: Submission, for meal: Meal) async throws -> String
    /// Throwing means that the job could not be reached now; it keeps its state.
    func reply(to request: Submission, job: String) async throws -> AnalysisReply
    /// Stops a job nobody waits for any more.
    /// Throwing means that the analysis was not told; the session tells it again later.
    func cancel(job: String) async throws
    /// Removes a meal with its photos and answers from the analysis. Throwing as for `cancel`.
    func forget(meal: UUID) async throws
}

nonisolated enum DemoReply: String, Codable, Sendable { case success, uncertain, offline, error, timeout, notFood }

/// Authored answers for the bundled example photos. It remembers nothing: the job says
/// what to answer and when, so a request survives a relaunch like a real one.
nonisolated struct DemoAnalyzer: MealAnalyzer {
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

    /// Only an unchanged dish keeps the products of its example photo.
    /// The demo sees nothing on the person's own photos.
    static func evidence(for input: MealInput, partial: Bool = false) -> Evidence {
        guard let key = input.photos.first?.demoKey else { return unrecognized(.insufficient) }
        let dish = StoryDesign.current.dish(key)
        let note = input.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let oil = dish.key == "meal" && note == "С оливковым маслом"
        guard input.name.isEmpty || input.name == dish.name, note.isEmpty || note == "Соус отдельно" || oil
        else { return unrecognized(.insufficient) }

        let photos = input.photos.filter { $0.demoKey == dish.key }.map(\.id.uuidString)
        var components = dish.components.map {
            Evidence.Component(
                label: $0.label, directions: $0.directions, photoIds: photos, source: .image, certainty: $0.certainty)
        }
        if oil {
            components.append(
                .init(
                    label: "оливковое масло", directions: [.unsaturatedFats], photoIds: [], source: .user,
                    certainty: .clear))
        }
        if partial {
            components.append(
                .init(
                    label: "заправка", directions: [.unsaturatedFats], photoIds: photos, source: .image,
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

    private static func unrecognized(_ outcome: Evidence.Outcome) -> Evidence {
        Evidence(
            schemaVersion: 1, outcome: outcome, dishName: "", components: [], unknowns: ["состав блюда"],
            assessment: .init(directions: .init(uniqueKeysWithValues: Direction.allCases.map { ($0, .unknown) })),
            provenance: provenance)
    }
    private static let provenance = Evidence.Provenance(
        provider: "demo", model: "storybook", promptVersion: "demo", rulesVersion: "demo")
}
