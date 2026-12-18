import Foundation

/// Four independent food directions. Raw values are the analysis server's contract.
nonisolated enum Direction: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case protein, fiberRichCarbs, unsaturatedFats, vegetablesFruit
}

/// Short names of the same directions in Storybook, the bundled art data and version 1 of the save.
nonisolated enum CampMetric: String, Codable, CodingKeyRepresentable, Sendable {
    case protein, carbs, fats, plants
    var direction: Direction {
        switch self {
        case .protein: .protein
        case .carbs: .fiberRichCarbs
        case .fats: .unsaturatedFats
        case .plants: .vegetablesFruit
        }
    }
}

/// What the analysis saw in one meal, exactly as the server returns it in `result`.
/// It names products only; amounts and wording belong to `MealRules`.
nonisolated struct Evidence: Codable, Equatable, Sendable {
    nonisolated enum Outcome: String, Codable, Sendable {
        case food
        case nonFood = "non_food"
        case insufficient = "insufficient_evidence"
    }
    nonisolated enum Presence: String, Codable, Sendable {
        case present
        case notObserved = "not_observed"
        case unknown
    }
    nonisolated enum Certainty: String, Codable, Sendable { case clear, uncertain }
    nonisolated enum Source: String, Codable, Sendable { case image, user }

    nonisolated struct Component: Codable, Equatable, Sendable {
        let label: String
        let directions: [Direction]
        /// Photos that show the product. Empty when the person named it.
        let photoIds: [String]
        let source: Source
        let certainty: Certainty
    }
    nonisolated struct Assessment: Codable, Equatable, Sendable {
        let directions: [Direction: Presence]
    }
    nonisolated struct Provenance: Codable, Equatable, Sendable {
        let provider, model, promptVersion, rulesVersion: String
    }

    let schemaVersion: Int
    let outcome: Outcome
    let dishName: String
    let components: [Component]
    let unknowns: [String]
    let assessment: Assessment
    let provenance: Provenance
}
