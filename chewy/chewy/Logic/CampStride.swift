import CoreGraphics
import Foundation

/// Chewy's steps on his way between two places, as `camp-stride.js` moves his legs in the story
/// «Путешествие · Живой лагерь». Joints are in the 506 × 1060 page of the hero: the planted foot moves
/// back under the pelvis while the other follows a smooth arc past it. `chewyTests/StrideCases.json`
/// keeps both sides the same.
nonisolated enum CampStride {
    struct Leg: Equatable, Sendable {
        var kneeX, kneeY, shift, footY: Double
        /// The boot's turn in degrees, round its heel.
        var turn: Double
        var arm: Double
    }
    struct Frame: Equatable, Sendable {
        /// The left leg, then the right one.
        var legs: [Leg]
        var turn, facing, rise, lean: Double
    }

    /// The legs at a share `t` of the way, eased, in `steps` steps; `dx` and `dy` are the way in
    /// points, `width` is his width at the goal in points.
    static func frame(at t: Double, steps: Int, dx: Double, dy: Double, width: Double) -> Frame {
        let count = Double(steps)
        let beat = t * count
        let fraction = beat.truncatingRemainder(dividingBy: 1)
        let turn = sin(min(1, min(beat, count - beat) * 1.45) * .pi / 2)
        let horizontal = min(120, abs(dx) * 506 / (width * count))
        let depth = min(50, abs(dy) * 506 / (width * count))
        let sign: Double = dx < 0 ? -1 : 1
        let down: Double = dy > 0 ? 1 : dy < 0 ? -1 : 0
        let rise = pow(sin(.pi * fraction), 2)
        let swing = fraction * fraction * (3 - 2 * fraction)
        let lean = turn * (0.35 + 0.65 * min(1, horizontal / 76))
        let legs = [-1.0, 1.0].enumerated().map { index, side in
            let lifting = Int(beat.rounded(.down)) % 2 == index
            let travel = (lifting ? 2 * swing - fraction - 0.5 : 0.5 - fraction) * turn
            let lift = (lifting ? rise * (43 + depth * 0.25) : 0) * turn
            let shift = travel * horizontal * sign - side * lean * 38
            let footY = travel * depth * down - lift
            let bend = lift * 0.87 * sign
            return Leg(
                kneeX: shift * 0.54 + bend, kneeY: footY * 0.45, shift: shift, footY: footY,
                turn: lifting ? sign * rise * 10 * turn : 0, arm: travel * sign * 31)
        }
        return Frame(legs: legs, turn: turn, facing: sign * turn, rise: rise, lean: lean)
    }

    /// One contour from the hip through the knee to the ankle, so a bent leg has no open seam:
    /// `legContour`, its numbers in the order the path writes them.
    static func contour(_ leg: Leg, index: Int, cut: String) -> [Double] {
        let shorts = cut == "shorts"
        let w: Double = shorts ? 21 : cut == "cargo" ? 33 : 23
        let h: Double = shorts ? 717 : 664
        let hip: Double = index == 1 ? 326 : 186
        let knee = (index == 1 ? 345 : 167) + leg.kneeX
        let y = (shorts ? 812 : 786) + leg.kneeY
        let ankle = (index == 1 ? 361 : 150) + leg.shift
        let end = (shorts ? 968 : 907) + leg.footY
        let bow = (ankle - knee) * 0.12
        return [
            hip - w, h, knee - w, y - 14, knee - w, y, knee - w + bow, y + 14, ankle - w, end, ankle + w, end,
            knee + w + bow, y + 14, knee + w, y, knee + w, y - 14, hip + w, h,
        ]
    }

    /// Above this line the trousers or the shorts stay as drawn; below it the legs step.
    static func hem(cut: String) -> Double { cut == "shorts" ? 747 : 690 }
    /// Each boot turns round its heel; the page splits into the two boots here.
    static let heels: [CGPoint] = [CGPoint(x: 150, y: 925), CGPoint(x: 361, y: 925)]
    static let middle: Double = 253
}
