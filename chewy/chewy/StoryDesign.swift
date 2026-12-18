import Foundation

/// Art, words and example dishes of the finished Storybook story.
nonisolated struct StoryDesign: Decodable, Sendable {
    nonisolated struct Assessment: Decodable, Sendable {
        let label, short, reason, next, tone: String
        let groups: [String: String]
        let qualities: [String]
    }
    nonisolated struct Product: Decodable, Sendable {
        let label: String
        let directions: [Direction]
        let certainty: Evidence.Certainty
    }
    nonisolated struct Dish: Decodable, Sendable {
        let key, name, label: String
        let assessment: Assessment
        let components: [Product]
    }
    nonisolated struct Component: Decodable, Identifiable, Sendable {
        let id, zone, board, name, mapping: String
        let metric: CampMetric
        let ratio: CGFloat
        let states: [String]
        let file: String?
        let sceneWidth: CGFloat?
        var direction: Direction { metric.direction }
        var asset: String { file ?? board.lowercased() }
        func image(_ stage: Int) -> String { "\(asset)-\(stage)" }
    }
    nonisolated struct Stop: Decodable, Sendable {
        let name, biome, place: String
        let x, y: Double
    }
    nonisolated struct Garden: Decodable, Identifiable, Sendable {
        let id, name, description: String
        let cost: Int
    }
    let frames: [String: [String: [Double]]]
    let stops: [Stop]
    let dishes: [Dish]
    let gardens: [Garden]
    let components, alternatives: [Component]
    let unknown: Assessment

    static let current: Self = {
        guard let url = Bundle.main.url(forResource: "StoryDesign", withExtension: "json"),
            let design = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        else { preconditionFailure("Missing bundled StoryDesign") }
        return design
    }()
    func dish(_ key: String) -> Dish { dishes.first { $0.key == key } ?? dishes[0] }

    /// Authored words for the example dishes, until the result screen describes the observations itself.
    func assessment(of evidence: Evidence) -> Assessment {
        switch MealRules.headline(of: evidence) {
        case .needsDetails: unknown
        case .partial:
            Assessment(
                label: "Состав понятен частично", short: "Есть что уточнить",
                reason: "Известные продукты учтены. Остальную часть состава пока нельзя уверенно определить.",
                next: "Можно уточнить ингредиенты и то, что осталось за кадром.", tone: "unknown", groups: [:],
                qualities: [])
        case .varied, .contributes, .noted:
            dishes.first { $0.name == evidence.dishName }?.assessment ?? unknown
        }
    }
}

nonisolated extension CampSave {
    /// The camp objects in the looks the person has chosen.
    var campComponents: [StoryDesign.Component] {
        StoryDesign.current.components.map { base in
            let id = equipment?[base.zone]
            return StoryDesign.current.alternatives.first { $0.zone == base.zone && $0.id == id } ?? base
        }
    }
}
