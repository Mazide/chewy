import Foundation
import SwiftUI
import Testing

@testable import chewy

/// Chewy's face and living head follow `ChewyFace.jsx` and `journey-camp.css`;
/// `prototype/src/core/hero-life.test.mjs` keeps the numbers the story's.
@MainActor struct HeroLifeTests {
    let hero = StoryDesign.current.hero

    @Test func aPoseIsTheCalmFaceWithItsOwnChanges() {
        let calm = FacePose.named("idle", in: hero.face)
        #expect(calm.values == hero.face.base)
        let happy = FacePose.named("happy", in: hero.face)
        #expect(happy["lid"] == 1 && happy["open"] == 28 && happy["blush"] == 0.68)
        #expect(happy["height"] == calm["height"] && happy["mouthY"] == 247)
        #expect(FacePose.named("nowhere", in: hero.face) == calm)
        #expect(Set(hero.face.expressions.keys) == ["idle", "curious", "surprised", "happy", "content", "returning", "sleepy", "sleeping"])
    }

    @Test func theEyesMoveFirstAndTheHeadSettlesLast() {
        let calm = FacePose.named("idle", in: hero.face)
        let asleep = FacePose.named("sleeping", in: hero.face)
        #expect(FacePose.between(calm, asleep, at: 0, delays: hero.face.delays) == calm)
        #expect(FacePose.between(calm, asleep, at: 1, delays: hero.face.delays) == asleep)
        let early = FacePose.between(calm, asleep, at: 0.2, delays: hero.face.delays)
        // The lids are already closing; the head has not moved, the mouth has barely started.
        #expect(early["lid"] > 0.08 && early["tilt"] == 0)
        #expect(abs(early["smile"] - calm["smile"]) < abs(asleep["smile"] - calm["smile"]) * 0.05)
        // Halfway through the eyes the change is eased: smoothstep(0.5) is one half.
        let half = FacePose.between(calm, asleep, at: 0.5, delays: [:])
        #expect(abs(half["tilt"] - asleep["tilt"] / 2) < 1e-9)
        #expect(hero.face.seconds(of: "sleeping") == 0.79 && hero.face.seconds(of: "curious") == 0.44)
    }

    private func close(_ a: [Double], _ b: [Double]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 1e-6 }
    }

    @Test func theLoopsKeepTheKeysOfTheStory() {
        let watch = hero.life.watch
        #expect(close(HeroLoop.value(of: watch, at: 0), [0, 0]))
        #expect(close(HeroLoop.value(of: watch, at: 0.28 * 8), [23, 10]))
        #expect(close(HeroLoop.value(of: watch, at: 0.8 * 8), [-18, 6]))
        // Between two keys the gaze eases: halfway in time it is halfway in place.
        let middle = HeroLoop.value(of: watch, at: 0.24 * 8)
        #expect(abs(middle[0] - 11.5) < 0.01 && abs(middle[1] - 5) < 0.01)
        // A loop starts again: the glance of the second round is the glance of the first.
        #expect(close(HeroLoop.value(of: hero.life.glance, at: 8 + 0.36 * 8), [4]))
        #expect(close(HeroLoop.value(of: hero.life.tuft, at: 0.4 * 3.8), [-1.4]))
        #expect(HeroLoop.blink(at: 1) == 1)
        #expect(abs(HeroLoop.blink(at: 0.885 * 5.3) - 0.09) < 1e-6)
        #expect(abs(HeroLoop.blink(at: 0.91 * 5.3) - 1) < 1e-6)
    }

    @Test func theHeadTurnsAboutItsNeckOnTheLayersPage() {
        let neck = HeroHead.unit(hero.pivots["head"])
        #expect(abs(neck.x - 256 / 506) < 1e-9 && abs(neck.y - 355.5 / 1060) < 1e-9)
        #expect(HeroHead.unit(nil) == .center)
    }
}
