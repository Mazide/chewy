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
        default: Strip(patches: Self.plain)
        }
    }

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
