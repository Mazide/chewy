import Foundation
import Testing

@testable import chewy

/// Chewy's steps are the story's: `StrideCases.json` is written from `camp-stride.js`.
struct CampStrideTests {
    struct Case: Decodable {
        struct Leg: Decodable { let kneeX, kneeY, shift, footY, turn, arm: Double }
        let t: Double
        let steps: Int
        let dx, dy, width: Double
        let turn, facing, rise, lean: Double
        let legs: [Leg]
        let contours: [String: [[Double]]]
    }

    @Test func theLegsStepAsInTheStory() throws {
        let cases = try JSONDecoder().decode([Case].self, from: fixture("StrideCases"))
        #expect(cases.count == 45)
        func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-6 }
        for item in cases {
            let frame = CampStride.frame(at: item.t, steps: item.steps, dx: item.dx, dy: item.dy, width: item.width)
            let at = "t \(item.t), \(item.steps) steps, \(item.dx) × \(item.dy)"
            #expect(close(frame.turn, item.turn) && close(frame.facing, item.facing), "\(at)")
            #expect(close(frame.rise, item.rise) && close(frame.lean, item.lean), "\(at)")
            for (index, leg) in frame.legs.enumerated() {
                let expected = item.legs[index]
                #expect(close(leg.kneeX, expected.kneeX) && close(leg.kneeY, expected.kneeY), "\(at)")
                #expect(close(leg.shift, expected.shift) && close(leg.footY, expected.footY), "\(at)")
                #expect(close(leg.turn, expected.turn) && close(leg.arm, expected.arm), "\(at)")
                for (cut, contours) in item.contours {
                    let numbers = CampStride.contour(leg, index: index, cut: cut)
                    #expect(numbers.count == contours[index].count)
                    #expect(zip(numbers, contours[index]).allSatisfy { close($0, $1) }, "\(cut) \(at)")
                }
            }
        }
    }

    @Test func standingStillHeKeepsHisFeet() {
        let start = CampStride.frame(at: 0, steps: 3, dx: 120, dy: 0, width: 100)
        #expect(start.turn == 0 && start.facing == 0)
        #expect(start.legs.allSatisfy { $0.shift == 0 && $0.footY == 0 && $0.turn == 0 })
        // Walking left, he faces left.
        #expect(CampStride.frame(at: 0.5, steps: 3, dx: -120, dy: 0, width: 100).facing < 0)
        #expect(CampStride.hem(cut: "shorts") == 747 && CampStride.hem(cut: "cargo") == 690)
    }
}
