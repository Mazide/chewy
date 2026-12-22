import CoreGraphics
import Foundation

/// Art, names and example dishes of the finished Storybook story.
nonisolated struct StoryDesign: Decodable, Sendable {
    nonisolated struct Product: Decodable, Sendable {
        @StoryWord var label: String
        let directions: [Direction]
        let certainty: Evidence.Certainty
    }
    /// An example photo and what the demo analysis names on it.
    nonisolated struct Dish: Decodable, Sendable {
        let key: String
        @StoryWord var name: String
        @StoryWord var label: String
        let components: [Product]
    }
    nonisolated struct Component: Decodable, Identifiable, Sendable {
        let id, zone, board: String
        @StoryWord var name: String
        @StoryWord var mapping: String
        let metric: CampMetric
        let ratio: CGFloat
        @StoryWords var states: [String]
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
        let id: String
        @StoryWord var name: String
        /// The name of its lit drawing.
        @StoryWord var pose: String
        /// Width over height of the drawing; its width, centre and ground line in parts of the screen.
        let ratio, size, x, ground: CGFloat
        static let stage = 2
    }
    nonisolated struct Stop: Decodable, Sendable {
        @StoryWord var name: String
        @StoryWord var place: String
        let biome: String
        let x, y: Double
    }
    nonisolated struct Garden: Decodable, Identifiable, Sendable {
        let id: String
        @StoryWord var name: String
        @StoryWord var description: String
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
    /// The camp at a stop of the journey, as the story «Путешествие · Живой лагерь» draws it:
    /// `JourneyBackdrop.jsx` and `journey-camp.css`.
    nonisolated struct Journey: Decodable, Sendable {
        /// Where a stop moves a zone: centre and ground line in parts of the screen.
        nonisolated struct Shift: Decodable, Sendable {
            let x, ground: CGFloat?
        }
        /// Where Chewy or the pet stands while Chewy does something: centre, ground line and width in
        /// parts of the screen. A missing number keeps the one under it.
        nonisolated struct Spot: Decodable, Sendable, Equatable {
            var x, ground, size: CGFloat?
            func over(_ base: Spot?) -> Spot {
                Spot(x: x ?? base?.x, ground: ground ?? base?.ground, size: size ?? base?.size)
            }
        }
        /// What moves a spot further: the variant of the stop, a short screen, the look of the fire.
        nonisolated struct ActionShifts: Decodable, Sendable {
            let variants: [[String: [String: Spot]]]
            let short: [String: [String: Spot]]
            let fires: [String: [String: [String: Spot]]]
        }
        /// Up to this height a stop gives some zones another width, in parts of the screen width.
        nonisolated struct Short: Decodable, Sendable {
            let height: CGFloat
            let sizes: [String: CGFloat]
        }
        /// The fire lights a piece in the evening and at night while it burns: a CSS filter
        /// and a warm shadow of `x`, `y` and blur in points.
        nonisolated struct Lit: Decodable, Sendable {
            let filter: String
            let shadow: [CGFloat]
        }
        nonisolated struct Firelight: Decodable, Sendable {
            let color: String
            let opacity: Double
            let pieces: [String: Lit]
        }
        /// The skyline of the sky over a stop, in the 600 × 1297 box of the sky, by biome.
        let horizon: CGFloat
        let horizons: [String: CGFloat]
        /// The filters of the time of day on the drawing of a stop.
        let tints: [String: String]
        /// What each variant of a stop moves. Every third stop has the same variant.
        let places: [[String: Shift]]
        let short: Short
        let firelight: Firelight
        /// Where an activity of the routine puts Chewy and the pet, as `journey-camp.css` does.
        let actions: [String: [String: Spot]]
        let actionShifts: ActionShifts

        func spot(_ zone: String, doing action: String, variant: Int, short: Bool, fire: String?) -> Spot? {
            guard var spot = actions[action]?[zone] else { return nil }
            if actionShifts.variants.indices.contains(variant), let shift = actionShifts.variants[variant][action]?[zone] {
                spot = shift.over(spot)
            }
            if short, let shift = actionShifts.short[action]?[zone] { spot = shift.over(spot) }
            if let fire, let shift = actionShifts.fires[fire]?[action]?[zone] { spot = shift.over(spot) }
            return spot
        }

        func skyline(of biome: String) -> CGFloat { horizons[biome] ?? horizon }
        /// The variant of a stop by its place on the journey, from 0: `variant: i % 3`.
        func variant(ofStop index: Int) -> Int { index % places.count }
        func tint(at phase: CampPhase) -> CampTint? { tints[phase.rawValue].flatMap(CampTint.init) }
    }
    /// Chewy's face and living head at a stop, as `ChewyFace.jsx` and `journey-camp.css` move them.
    /// Points are in the 506 × 1060 drawing of the hero, before the upper body's translation.
    nonisolated struct Hero: Decodable, Sendable {
        struct Face: Decodable, Sendable {
            let base: [String: Double]
            let expressions: [String: [String: Double]]
            let seconds: [String: Double]
            let delays: [String: Double]
            func seconds(of name: String) -> Double { seconds[name] ?? seconds["other"] ?? 0.44 }
        }
        /// CSS keyframes: each key is its share of the loop, then its values.
        struct Loop: Decodable, Sendable {
            let seconds: Double
            let keys: [[Double]]
        }
        struct Life: Decodable, Sendable {
            let glance, watch, tuft: Loop
            let squeeze, settle: Double
        }
        /// What Chewy's face, head and arms do while he does something at a stop, as `JourneyLife.jsx`
        /// and `journey-camp.css` draw it.
        struct Actions: Decodable, Sendable {
            /// The head's turn in degrees, the gaze's shift and the fringe's sway in points of the page.
            struct Pose: Decodable, Sendable {
                var turn, sight, down, fringe: Double?
            }
            /// The glad arms swing up and back `count` times, by `angle` degrees round `pivot`.
            struct Cheer: Decodable, Sendable {
                let seconds: Double
                let count: Int
                let angle: Double
                let pivot: [Double]
            }
            /// A thing comes up from `rise` points below as it shows.
            struct Rise: Decodable, Sendable {
                let seconds, rise: Double
            }
            /// The water runs from the can: the dashes move by `offset` each `seconds`.
            struct Water: Decodable, Sendable {
                let seconds, offset: Double
            }
            /// Chewy inside his tent or hammock.
            struct Inside: Decodable, Sendable {
                /// Left, top, width and height in parts of the shelter, then a turn in degrees.
                let frames: [String: [Double]]
                /// The ellipse that shows him: radii and centre in parts of the view.
                let clip: [Double]
                /// Shifts in parts of his height: he dozes, or ducks down and peeks out again.
                let doze, peek: Loop
                let emerge: Rise

                /// The window of an activity in the shelter's room, before it turns by `turn(of:)`.
                func window(of action: String, in shelter: CGRect) -> CGRect? {
                    guard let frame = frames[action], frame.count == 5 else { return nil }
                    return CGRect(
                        x: shelter.minX + shelter.width * frame[0], y: shelter.minY + shelter.height * frame[1],
                        width: shelter.width * frame[2], height: shelter.height * frame[3])
                }
                func turn(of action: String) -> Double { frames[action]?[4] ?? 0 }
            }
            let expressions: [String: String]
            /// What he does, in words: the buttons of the pieces that send him to it, as the story's `actions`.
            let labels: [String: String]
            let poses: [String: Pose]
            /// The activities in which he holds his arms otherwise, and those in which he sleeps.
            let arms, asleep: [String]
            /// A sleeping face squeezes the eyes to a line: width and height.
            let eyes: [Double]
            /// The glad hop, in parts of his height.
            let hop: Loop
            let cheer: Cheer
            let lift: Rise
            let water: Water
            /// Seconds the pet takes to come to him.
            let pet: Double
            let inside: Inside

            func expression(of action: String) -> String { expressions[action] ?? "idle" }
            func label(of action: String) -> String { labels[action].map(String.story) ?? action }
        }
        let face: Face
        let pivots: [String: [Double]]
        let life: Life
        let actions: Actions
    }
    let scene: [String: Place]
    let backdrop: Backdrop
    let journey: Journey
    let hero: Hero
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
    /// A piece of the camp fills it in its own proportions. At a stop of the journey, the stop's
    /// variant moves the fire, the pet and the garden, and its rules win over a look's own place.
    /// While Chewy does something at a stop, he and the pet stand where the activity puts them.
    func room(
        _ zone: String, of piece: Component? = nil, in screen: CGSize, stop variant: Int? = nil, action: String? = nil,
        fire: String? = nil
    ) -> CGRect? {
        guard let place = scene[zone], place.shape.count == 2, place.shape[1] > 0 else { return nil }
        // The garden decor stands in the garden's place.
        let shift = variant.flatMap {
            journey.places.indices.contains($0) ? journey.places[$0][zone == "gardenDecor" ? "garden" : zone] : nil
        }
        let isShort = variant != nil && screen.height <= journey.short.height
        let spot = variant.flatMap { variant in
            action.flatMap { journey.spot(zone, doing: $0, variant: variant, short: isShort, fire: fire) }
        }
        let short = isShort ? journey.short.sizes[zone] : nil
        let width = screen.width * (spot?.size ?? short ?? piece?.size ?? place.size)
        let height = width / (piece?.ratio ?? place.shape[0] / place.shape[1])
        let line = screen.height <= Self.shortScreen ? place.shortGround ?? place.ground : place.ground
        let ground = screen.height * (spot?.ground ?? shift?.ground ?? piece?.ground ?? line)
        // A wide piece near the edge stays on the screen.
        let centre = max(width / 2, screen.width * (spot?.x ?? shift?.x ?? piece?.x ?? place.x))
        return CGRect(x: centre - width / 2, y: ground - height, width: width, height: height)
    }
    /// The stop whose drawing a camp background shows, by its place on the journey from 0: the current
    /// stop by default (“Along the route”), the first stop of a biome for its trail from the backpack.
    /// Nil for a scenery or a picture.
    func journeyStop(for background: String?, current: Int) -> Int? {
        guard let background, background != "world-auto" else { return current }
        guard background.hasPrefix("world-") else { return nil }
        let biome = background.dropFirst("world-".count)
        return stops.firstIndex { $0.biome == biome }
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
