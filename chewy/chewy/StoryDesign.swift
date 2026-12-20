import CoreGraphics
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
        /// Another look may bring its own width and centre, in parts of the screen width,
        /// and its own ground line, in parts of the screen height.
        let size, x, ground: CGFloat?
        var direction: Direction { metric.direction }
        var asset: String { file ?? board.lowercased() }
        /// The drawing of a stage in the style v1.
        func drawing(_ stage: Int) -> String { StyleV1.piece(asset, stage) }
    }
    /// A light that only decorates the camp, as `.camp-decor` does in the story: it stands in the
    /// middle of the clearing behind the pieces, always lit, and food does not change it.
    nonisolated struct Light: Decodable, Identifiable, Sendable {
        let id, name: String
        /// The name of its lit drawing.
        let pose: String
        /// Width over height of the drawing; its width, centre and ground line in parts of the screen.
        let ratio, size, x, ground: CGFloat
        static let stage = 2
    }
    nonisolated struct Stop: Decodable, Sendable {
        let name, biome, place: String
        let x, y: Double
    }
    nonisolated struct Garden: Decodable, Identifiable, Sendable {
        let id, name, description: String
        let cost: Int
    }
    /// Where a zone of the camp is, as the Storybook scene «B · У костра» places it.
    nonisolated struct Place: Decodable, Sendable {
        /// Centre and ground line in parts of the screen, width in parts of its width.
        let x, ground, size: CGFloat
        /// Width and height of the room in any unit: only their proportion counts.
        let shape: [CGFloat]
        /// The ground line on a short screen.
        let shortGround: CGFloat?
        /// The piece looks the other way.
        let mirrored: Bool?
    }
    /// The camp backdrop of style v1, as `CampBackdrop.jsx` draws it: the numbers of its sky in the
    /// 600 × 1297 box of its SVG layers, and the filters of the time of day from the story's CSS.
    nonisolated struct Backdrop: Decodable, Sendable {
        /// The scene that stands for a biome of the journey. A biome without one keeps its own picture.
        let biomes: [String: String]
        /// Height of the eastern skyline at the sunrise position in each scene.
        let horizons: [String: CGFloat]
        /// Visible depth of water below the skyline in the reflected sun's path.
        let waterDepth: [String: CGFloat]
        let sunriseX: CGFloat
        /// Top, middle and skyline colours of the sky by phase, then by weather.
        let skyColors: [String: [String: [String]]]
        let stars: [[CGFloat]]
        /// The outline of a cloud, and where each cloud stands: x, y and scale.
        let cloud: String
        let cloudBanks: [[CGFloat]]
        /// Fill and outline of the clouds by phase; `rain` and `nightRain` replace them in rain.
        let clouds: [String: [String]]
        /// The colour of the drops by day and at night.
        let rain: [String: String]
        /// CSS filters by layer (`backdrop`, `pieces`) and phase.
        let tints: [String: [String: String]]
    }
    let scene: [String: Place]
    let backdrop: Backdrop
    let stops: [Stop]
    let dishes: [Dish]
    let gardens: [Garden]
    let components, alternatives: [Component]
    let lights: [Light]

    static let current: Self = {
        guard let url = Bundle.main.url(forResource: "StoryDesign", withExtension: "json"),
            let design = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        else { preconditionFailure("Missing bundled StoryDesign") }
        return design
    }()
    func dish(_ key: String) -> Dish { dishes.first { $0.key == key } ?? dishes[0] }

    /// The room of a zone on a screen: centred on its place and standing on its ground line.
    /// A piece of the camp fills it in its own proportions.
    func room(_ zone: String, of piece: Component? = nil, in screen: CGSize) -> CGRect? {
        guard let place = scene[zone], place.shape.count == 2, place.shape[1] > 0 else { return nil }
        let width = screen.width * (piece?.size ?? place.size)
        let height = width / (piece?.ratio ?? place.shape[0] / place.shape[1])
        let line = screen.height <= Self.shortScreen ? place.shortGround ?? place.ground : place.ground
        let ground = screen.height * (piece?.ground ?? line)
        // A wide piece near the edge stays on the screen.
        let centre = max(width / 2, screen.width * (piece?.x ?? place.x))
        return CGRect(x: centre - width / 2, y: ground - height, width: width, height: height)
    }
    /// Where a light stands: its drawing, centred on its place and standing on its ground line.
    func room(of light: Light, in screen: CGSize) -> CGRect {
        let width = screen.width * light.size
        let height = width / light.ratio
        return CGRect(
            x: screen.width * light.x - width / 2, y: screen.height * light.ground - height, width: width, height: height)
    }
    /// Up to this height the scene is the short one, as in the story.
    static let shortScreen: CGFloat = 720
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
