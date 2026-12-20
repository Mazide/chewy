import SwiftUI

enum CampSky: String {
    case clear, cloudy, rain

    static let current: Self = {
        #if DEBUG
            if let value = ProcessInfo.processInfo.environment["CHEWY_STORY_WEATHER"],
                let sky = Self(rawValue: value)
            {
                return sky
            }
        #endif
        return .clear
    }()
}

/// Soft round patches inside a box. Places and radii are parts of the box,
/// the way CSS writes `radial-gradient(ellipse rx ry at x y, …)`.
struct CampShade: View {
    struct Patch {
        var x: CGFloat = 0.5
        var y: CGFloat = 0.5
        /// The farthest corner by default: plain `radial-gradient(ellipse, …)`.
        var rx: CGFloat = 0.5.squareRoot()
        var ry: CGFloat = 0.5.squareRoot()
        let stops: [Gradient.Stop]
    }
    let patches: [Patch]

    static func ink(_ hex: UInt32, _ alpha: Double, at location: CGFloat = 0) -> Gradient.Stop {
        Gradient.Stop(
            color: Color(
                red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                blue: Double(hex & 0xFF) / 255
            ).opacity(alpha), location: location)
    }

    @Environment(\.campTint) private var tint

    var body: some View {
        Canvas { context, size in
            var context = context
            context.tint(tint)
            for patch in patches {
                var layer = context
                layer.translateBy(x: size.width * patch.x, y: size.height * patch.y)
                layer.scaleBy(x: size.width * patch.rx, y: size.height * patch.ry)
                layer.fill(
                    Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                    with: .radialGradient(Gradient(stops: patch.stops), center: .zero, startRadius: 0, endRadius: 1))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A flat shade in the shape of a cloth on the grass, the way CSS clips a background to `polygon(…)`.
/// The corners are parts of the box.
struct CampCloth: View {
    let corners: [(CGFloat, CGFloat)]
    let color: Color

    @Environment(\.campTint) private var tint

    var body: some View {
        Canvas { context, size in
            var context = context
            context.tint(tint)
            var path = Path()
            path.addLines(corners.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) })
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What a piece of the camp leaves on the ground, as the Storybook scene «B · У костра» draws it.
/// It fills the room of the piece, so it goes under the piece in the same frame.
struct CampFootprint: View {
    /// The art that stands here, or the zone when it is not a piece of the camp.
    let piece: String
    let stage: Int
    var night = false

    /// A strip along the ground line: overhang at each side, lift above the line and height,
    /// all in parts of the room.
    private struct Strip {
        var side: CGFloat = 0
        var lift: CGFloat = 0
        var height: CGFloat = 0.12
        let patches: [CampShade.Patch]
    }
    private static let plain = [
        CampShade.Patch(stops: [
            CampShade.ink(0x332911, 0.333), CampShade.ink(0x333308, 0.133, at: 0.54), CampShade.ink(0x333308, 0, at: 0.72),
        ])
    ]
    private var strip: Strip {
        switch piece {
        case "wagon":
            Strip(
                height: 0.14,
                patches: [.init(stops: [CampShade.ink(0x342919, 0.44), CampShade.ink(0x342919, 0, at: 0.71)])])
        case "branch-hut":
            // One patch under each pole and a broad one under the roof.
            Strip(
                lift: 0.03, height: 0.28,
                patches: [
                    .init(
                        x: 0.50, y: 0.43, rx: 0.49, ry: 0.45,
                        stops: [
                            CampShade.ink(0x362711, 0.5), CampShade.ink(0x463317, 0.26, at: 0.73),
                            CampShade.ink(0x463317, 0, at: 1),
                        ]),
                    .init(
                        x: 0.90, y: 0.39, rx: 0.08, ry: 0.12,
                        stops: [CampShade.ink(0x392716, 0.533), CampShade.ink(0x392716, 0, at: 1)]),
                    .init(
                        x: 0.11, y: 0.45, rx: 0.09, ry: 0.12,
                        stops: [CampShade.ink(0x392716, 0.533), CampShade.ink(0x392716, 0, at: 1)]),
                    .init(
                        x: 0.51, y: 0.82, rx: 0.06, ry: 0.10,
                        stops: [CampShade.ink(0x392716, 0.6), CampShade.ink(0x392716, 0, at: 1)]),
                ])
        case "tripod-pot", "kettle-fire", "vegetable-spit", "flatbread-hearth":
            // Bare earth around a cooking fire.
            Strip(
                side: 0.15, lift: -0.03, height: 0.29,
                patches: [
                    .init(stops: [
                        CampShade.ink(0x392312, 0.6), CampShade.ink(0xAB8054, 0.733, at: 0.51),
                        CampShade.ink(0xAB8054, 0, at: 0.70),
                    ])
                ])
        case "firefly-jar": Strip(lift: 0.11, patches: Self.plain)
        // The supplies shade in the coordinates of their drawings, over the whole room.
        case "provisions-shelf":
            // Under each leg, and a wide shade under the shelves.
            Strip(
                height: 1,
                patches: [
                    .init(x: 0.52, y: 0.89, rx: 0.51, ry: 0.10, stops: Self.fade(0x392715, 0x70)),
                    .init(x: 0.90, y: 0.89, rx: 0.07, ry: 0.03, stops: Self.fade(0x332112, 0x8C)),
                    .init(x: 0.20, y: 0.84, rx: 0.07, ry: 0.03, stops: Self.fade(0x332112, 0x8C)),
                    .init(x: 0.77, y: 0.96, rx: 0.09, ry: 0.03, stops: Self.fade(0x332112, 0xAB)),
                    .init(x: 0.11, y: 0.89, rx: 0.09, ry: 0.03, stops: Self.fade(0x332112, 0xAB)),
                ])
        case "provisions-crate":
            Strip(
                height: 1,
                patches: [
                    .init(x: 0.14, y: 0.84, rx: 0.18, ry: 0.05, stops: Self.fade(0x362615, 0x99)),
                    .init(x: 0.69, y: 0.94, rx: 0.19, ry: 0.05, stops: Self.fade(0x362615, 0x99)),
                    .init(x: 0.50, y: 0.82, rx: 0.52, ry: 0.14, stops: Self.fade(0x33220E, 0x99)),
                ])
        case "provisions-basket", "provisions-sack":
            Strip(height: 1, patches: Self.supplies)
        case "tipi" where stage == 0:
            // The poles lie on the ground, each with its own shade.
            Strip(
                height: 0.22,
                patches: [
                    .init(x: 0.50, y: 0.60, rx: 0.49, ry: 0.40, stops: Self.fade(0x392716, 0x55)),
                    .init(x: 0.89, y: 0.51, rx: 0.07, ry: 0.12, stops: Self.fade(0x392716, 0x99)),
                    .init(x: 0.64, y: 0.86, rx: 0.07, ry: 0.12, stops: Self.fade(0x392716, 0x99)),
                    .init(x: 0.23, y: 0.86, rx: 0.07, ry: 0.12, stops: Self.fade(0x392716, 0x99)),
                    .init(x: 0.09, y: 0.60, rx: 0.07, ry: 0.12, stops: Self.fade(0x392716, 0x99)),
                ])
        case "tipi":
            Strip(
                height: 0.22,
                patches: [
                    .init(x: 0.49, y: 0.59, rx: 0.47, ry: 0.45, stops: Self.fade(0x392716, 0x77)),
                    .init(
                        x: 0.49, y: 0.63, rx: 0.44, ry: 0.37,
                        stops: [
                            CampShade.ink(0x372514, 0.6), CampShade.ink(0x392716, 0.4, at: 0.74),
                            CampShade.ink(0x392716, 0, at: 1),
                        ]),
                ])
        case "hammock":
            // Under each post, and a soft shade under the hammock.
            Strip(
                height: 0.24,
                patches: [
                    .init(x: 0.50, y: 0.56, rx: 0.46, ry: 0.43, stops: Self.fade(0x392716, 0x66)),
                    .init(x: 0.85, y: 0.38, rx: 0.08, ry: 0.15, stops: Self.fade(0x392716, 0xBB)),
                    .init(x: 0.16, y: 0.74, rx: 0.08, ry: 0.15, stops: Self.fade(0x392716, 0xBB)),
                ])
        case "strawberries", "sunflowers":
            Strip(
                side: 0.04, lift: -0.01, height: 0.18,
                patches: [.init(stops: [CampShade.ink(0x392716, 0.6), CampShade.ink(0x392716, 0, at: 0.71)])])
        case "light":
            Strip(
                side: 0.12, lift: -0.03, height: 0.14,
                patches: [.init(stops: [CampShade.ink(0x35230F, 0.4), CampShade.ink(0x35230F, 0, at: 0.72)])])
        default: Strip(patches: Self.plain)
        }
    }
    /// `radial-gradient(…, #rrggbbaa, transparent)`.
    private static func fade(_ hex: UInt32, _ alpha: UInt32) -> [Gradient.Stop] {
        [CampShade.ink(hex, Double(alpha) / 255), CampShade.ink(hex, 0, at: 1)]
    }
    /// What the supplies leave on the ground unless a look has its own.
    private static let supplies: [CampShade.Patch] = [
        .init(x: 0.52, y: 0.91, rx: 0.51, ry: 0.10, stops: fade(0x382515, 0x57)),
        .init(x: 0.51, y: 0.92, rx: 0.38, ry: 0.06, stops: fade(0x342111, 0x85)),
    ]

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            switch piece {
            case "tent":
                // The contact edge follows the cropped artboard of the tent.
                Image(decorative: "camp-tent-ground").resizable().frame(width: w, height: h)
                if stage == 0 {
                    // The canvas on the ground shades a little more at its far end.
                    CampShade(patches: [
                        .init(stops: [CampShade.ink(0x3B2B18, 0.467), CampShade.ink(0x3B2B18, 0, at: 0.72)])
                    ])
                    .frame(width: w * 0.43, height: h * 0.07)
                    .rotationEffect(.degrees(-7))
                    .position(x: w * 0.705, y: h * 0.925)
                }
            case "campfire":
                Image(decorative: "camp-fire-ground").resizable()
                    .colorMultiply(Color(white: night ? 0.75 : 1)).saturation(night ? 0.85 : 1)
                    .frame(width: w * 1.5, height: h).position(x: w / 2, y: h / 2)
            case "provisions-picnic":
                // The cloth itself shades the grass: folded, then spread out.
                CampCloth(
                    corners: stage == 0
                        ? [(0.18, 0.74), (0.42, 0.59), (0.81, 0.77), (0.59, 0.94)]
                        : [(0.03, 0.74), (0.33, 0.41), (0.96, 0.56), (0.71, 0.97), (0.12, 0.85)],
                    color: CampShade.ink(0x372414, 0.4).color
                ).frame(width: w, height: h)
            case "provisions-sack" where stage == 0:
                // The rolled-up sack lies askew: `skewY(-7deg)` about the middle of the room.
                let slant = tan(-7 * CGFloat.pi / 180)
                CampShade(patches: [.init(x: 0.50, y: 0.87, rx: 0.45, ry: 0.07, stops: Self.fade(0x33220E, 0x88))])
                    .frame(width: w, height: h)
                    .transformEffect(CGAffineTransform(a: 1, b: slant, c: 0, d: 1, tx: 0, ty: -w / 2 * slant))
            default:
                let band = strip
                CampShade(patches: band.patches)
                    .frame(width: w * (1 + 2 * band.side), height: h * band.height)
                    .position(x: w / 2, y: h * (1 - band.lift - band.height / 2))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The warm light a burning fire throws around itself at night. It fills the room of the fire.
struct CampFireGlow: View {
    var body: some View {
        GeometryReader { g in
            CampShade(patches: [
                .init(
                    x: 0.5, y: 0.56, rx: 0.5, ry: 0.44,
                    stops: [
                        CampShade.ink(0xFFA429, 0.25), CampShade.ink(0xFFAC35, 0.10, at: 0.58),
                        CampShade.ink(0xFFAC35, 0, at: 1),
                    ])
            ])
            .frame(width: g.size.width * 2.24, height: g.size.height * 1.12)
            .position(x: g.size.width / 2, y: g.size.height * 0.78)
        }
        .blendMode(.screen)
    }
}
