import Foundation

/// Art, names and example dishes of the finished Storybook story.
nonisolated struct StoryDesign: Decodable, Sendable {
    nonisolated struct Product: Decodable, Sendable {
        let label: String
        let directions: [Direction]
        let certainty: Evidence.Certainty
    }
    /// An example photo and what the demo analysis names on it.
    nonisolated struct Dish: Decodable, Sendable {
        let key, name, label: String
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

    static let current: Self = {
        guard let url = Bundle.main.url(forResource: "StoryDesign", withExtension: "json"),
            let design = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        else { preconditionFailure("Missing bundled StoryDesign") }
        return design
    }()
    func dish(_ key: String) -> Dish { dishes.first { $0.key == key } ?? dishes[0] }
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
