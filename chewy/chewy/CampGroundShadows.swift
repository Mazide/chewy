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

    var diffusion: CGFloat {
        switch self {
        case .clear: 1
        case .cloudy: 0.55
        case .rain: 0.32
        }
    }
}

struct CampGroundShadow: View {
    let piece: String
    let stage: Int
    let hour: Int
    let sky: CampSky
    var decoratedGarden = false

    // Footprints use the same cropped artboard as the piece above them.
    private var footprint: (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        switch piece {
        case "hero": (0.5, 0.984, 0.84, 0.038)
        case "tent": (0.51, 0.85, stage == 0 ? 0.72 : 0.83, 0.09)
        case "wagon": (0.49, 0.9, 0.85, 0.08)
        case "branch-hut": (0.50, 0.84, 0.86, 0.085)
        case "firefly-jar": (0.50, 0.85, 0.58, 0.06)
        case "paper-lantern": (0.77, 0.95, 0.44, 0.05)
        case "tripod-pot", "vegetable-spit", "kettle-fire", "flatbread-hearth": (0.50, 0.914, 0.83, 0.07)
        case "lantern": (0.51, 0.965, 0.79, 0.057)
        case "campfire": (0.50, 0.875, 0.81, 0.08)
        default: (0.50, decoratedGarden ? 0.978 : 0.956, decoratedGarden ? 0.72 : 0.58, 0.062)
        }
    }

    private var light: (offset: CGFloat, opacity: Double) {
        switch hour {
        case 6..<10: (0.065, 0.23)
        case 10..<17: (-0.012, 0.20)
        case 17..<21: (-0.075, 0.23)
        default: (-0.007, 0.13)
        }
    }

    // One slightly uneven brush shape, kept broad at the feet with a shallow tapered end.
    private static let dab = Path { path in
        path.move(to: CGPoint(x: 0, y: 0.59))
        path.addQuadCurve(to: CGPoint(x: 0.29, y: 0.14), control: CGPoint(x: 0.035, y: 0.27))
        path.addQuadCurve(to: CGPoint(x: 0.72, y: 0.16), control: CGPoint(x: 0.49, y: -0.06))
        path.addQuadCurve(to: CGPoint(x: 1, y: 0.55), control: CGPoint(x: 0.87, y: 0.23))
        path.addQuadCurve(to: CGPoint(x: 0.79, y: 0.78), control: CGPoint(x: 0.98, y: 0.69))
        path.addQuadCurve(to: CGPoint(x: 0.36, y: 0.97), control: CGPoint(x: 0.63, y: 1.05))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0.59), control: CGPoint(x: 0.05, y: 0.95))
        path.closeSubpath()
    }

    var body: some View {
        Canvas { context, size in
            let anchor = footprint
            let width = size.width * anchor.width
            let height = size.height * anchor.height
            let offset = light.offset * sky.diffusion
            context.translateBy(x: size.width * (anchor.x + offset), y: size.height * anchor.y)
            context.scaleBy(x: offset > 0 ? width : -width, y: height)
            context.translateBy(x: -0.5, y: -0.5)
            context.opacity = light.opacity * (0.65 + 0.35 * sky.diffusion)
            context.fill(Self.dab, with: .color(Color(red: 0.28, green: 0.25, blue: 0.18)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
