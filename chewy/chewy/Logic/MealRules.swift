import Foundation

/// Camp stage of every direction, from 0 to 2.
typealias Stages = [Direction: Int]

/// What one meal adds to the camp. Directions without a confirmed product are absent.
nonisolated struct Contribution: Codable, Equatable, Sendable {
    nonisolated struct Share: Codable, Equatable, Sendable {
        let amount: Double
        /// Products behind the amount, in the order the analysis named them.
        let sources: [String]
    }
    let shares: [Direction: Share]
    let rulesVersion: Int
}

/// Turns observations into camp progress. The same rules live in `prototype/src/core/meal-rules.js`.
nonisolated enum MealRules {
    static let version = 1

    /// Counts clearly identified products only. The same product named twice counts once.
    static func contribution(of evidence: Evidence, portion: Portion) -> Contribution {
        var products: [Direction: [String]] = [:]
        if evidence.outcome == .food {
            for component in evidence.components where component.certainty == .clear {
                for direction in component.directions {
                    let known = products[direction, default: []].map(normalized)
                    guard !known.contains(normalized(component.label)) else { continue }
                    products[direction, default: []].append(component.label)
                }
            }
        }
        let shares = products.mapValues { sources in
            let extra = Double(sources.count - 1) * GameConfig.nextProduct
            let amount = min(GameConfig.mealLimit, GameConfig.firstProduct + extra)
            return Contribution.Share(amount: amount * GameConfig.portionFactor(portion), sources: sources)
        }
        return Contribution(shares: shares, rulesVersion: version)
    }

    static func amount(of direction: Direction, in contributions: [Contribution]) -> Double {
        contributions.reduce(0) { $0 + ($1.shares[direction]?.amount ?? 0) }
    }

    static func stages(_ contributions: [Contribution]) -> Stages {
        Dictionary(
            uniqueKeysWithValues: Direction.allCases.map { direction in
                let total = amount(of: direction, in: contributions)
                return (direction, GameConfig.stageBoundaries.filter { total >= $0 }.count)
            })
    }

    nonisolated enum Headline: String, Sendable {
        /// Three or four directions are confirmed.
        case varied
        case contributes
        /// Something visible could not be identified and may add a direction.
        case partial
        case needsDetails
        /// Food without any of the four directions.
        case noted

        /// The camp got less than the meal may hold until the person corrects the record.
        var needsCorrection: Bool { self == .partial || self == .needsDetails }
    }

    static func headline(of evidence: Evidence) -> Headline {
        let clear = evidence.components.filter { $0.certainty == .clear }
        guard evidence.outcome == .food, !clear.isEmpty else { return .needsDetails }
        let confirmed = Set(clear.flatMap(\.directions))
        if !Set(evidence.components.flatMap(\.directions)).isSubset(of: confirmed) { return .partial }
        if confirmed.isEmpty { return .noted }
        return confirmed.count >= 3 ? .varied : .contributes
    }

    /// What the result says about a meal: its products in three lists, never amounts.
    /// A product is listed once: seen on a photo, named by the person, or still unclear.
    nonisolated struct Summary: Equatable, Sendable {
        let headline: Headline
        let seen, named, unclear: [String]
    }

    static func summary(of evidence: Evidence) -> Summary {
        var listed = Set<String>()
        func fresh(_ texts: [String]) -> [String] {
            texts.map(normalized).filter { !$0.isEmpty && listed.insert($0).inserted }
        }
        let clear = evidence.outcome == .food ? evidence.components.filter { $0.certainty == .clear } : []
        let seen = fresh(clear.filter { $0.source == .image }.map(\.label))
        let named = fresh(clear.filter { $0.source == .user }.map(\.label))
        let unclear = fresh(
            evidence.components.filter { $0.certainty == .uncertain }.map(\.label) + evidence.unknowns)
        return Summary(headline: headline(of: evidence), seen: seen, named: named, unclear: unclear)
    }

    /// One line about the records of a day.
    nonisolated struct DayVerdict: Equatable, Sendable {
        nonisolated enum Key: String, Sendable {
            /// A record waits for a correction.
            case unclear
            /// Something is confirmed, vegetables and fruit are not.
            case vegetables
            case varied, building
        }
        let key: Key
        /// Directions with a confirmed product.
        let directions: [Direction]
    }

    static func verdict(of day: [AcceptedResult]) -> DayVerdict {
        let directions = Direction.allCases.filter { direction in
            day.contains { $0.contribution.shares[direction] != nil }
        }
        let unclear = day.contains { headline(of: $0.evidence).needsCorrection }
        let key: DayVerdict.Key =
            unclear
            ? .unclear
            : !directions.isEmpty && !directions.contains(.vegetablesFruit)
                ? .vegetables : directions.count >= 3 ? .varied : .building
        return DayVerdict(key: key, directions: directions)
    }

    private static func normalized(_ label: String) -> String {
        label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
