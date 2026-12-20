import CoreGraphics
import Foundation
import Testing

@testable import chewy

/// Chewy's day at a stop: the routine's clock and the walk between places of `useCampTravel.js`.
struct CampLifeTests {
    @Test func theClockWaitsAsTheStoryDoes() {
        let built = CampRoutine.Stages(shelter: 2, fire: 2, supplies: 2, garden: 2)
        var clock = CampRoutine.Clock()
        #expect(clock.wait == 8.5)
        clock = clock.advanced(phase: "night", stages: built, shelter: "tent")
        #expect(clock == CampRoutine.Clock(activity: "warm", last: "warm"))
        #expect(clock.wait == 6.2)
        clock = clock.advanced(phase: "night", stages: built, shelter: "tent")
        #expect(clock == CampRoutine.Clock(activity: nil, last: "warm"))
        #expect(clock.wait == 14)
        clock = clock.advanced(phase: "night", stages: built, shelter: "tent")
        #expect(clock.activity == "sleep" && clock.wait == 15)
        #expect(CampRoutine.inShelter("sleep") && !CampRoutine.inShelter("warm"))
    }

    @Test func aWalkTakesStepsOfAThirdOfHisWidth() {
        let to = CGRect(x: 100, y: 300, width: 100, height: 200)
        let from = to.offsetBy(dx: 96, dy: 0)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let walk = CampTravel(from: from, to: to, start: start, entering: false, fromDoor: false)
        // 96 points are three steps of 32: 0.43 + 3 × 0.255 seconds.
        #expect(walk.steps == 3)
        #expect(abs(walk.duration - 1.195) < 1e-9)
        #expect(walk.room(at: start) == from)
        #expect(walk.room(at: start.addingTimeInterval(walk.duration)) == to)
        // Halfway in time is halfway along the way: the ease is symmetric.
        #expect(abs(walk.room(at: start.addingTimeInterval(walk.duration / 2)).midX - 198) < 1e-9)
        // A long walk is capped; a short one still takes two steps.
        #expect(CampTravel(from: to.offsetBy(dx: 900, dy: 0), to: to, start: start, entering: false, fromDoor: false).duration == 2.25)
        #expect(CampTravel(from: to.offsetBy(dx: 1, dy: 0), to: to, start: start, entering: false, fromDoor: false).steps == 2)
    }

    @Test func intoTheShelterHeFadesAtTheEndAndOutOfItAtTheStart() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let to = CGRect(x: 0, y: 0, width: 50, height: 100)
        let from = CGRect(x: 200, y: 0, width: 100, height: 200)
        let entering = CampTravel(from: from, to: to, start: start, entering: true, fromDoor: false)
        #expect(entering.look(at: start).opacity == 1)
        #expect(entering.look(at: start).scale == 2)
        #expect(entering.look(at: start.addingTimeInterval(entering.duration)).opacity == 0)
        let leaving = CampTravel(from: to, to: from, start: start, entering: false, fromDoor: true)
        #expect(leaving.look(at: start).opacity == 0)
        #expect(leaving.look(at: start.addingTimeInterval(leaving.duration / 6)).opacity == 1)
    }

    @Test func gladArmsSwingUpAndBackThreeTimes() {
        let cheer = StoryDesign.current.hero.actions.cheer
        #expect(abs(HeroArmsArt.cheer(cheer, at: 0)) < 1e-6)
        #expect(abs(HeroArmsArt.cheer(cheer, at: 0.65 - 1e-9) - 13) < 1e-6)
        #expect(abs(HeroArmsArt.cheer(cheer, at: 1.3 - 1e-9)) < 1e-6)
        #expect(abs(HeroArmsArt.cheer(cheer, at: 1.95 - 1e-9) - 13) < 1e-6)
        // Then the arms are down again.
        #expect(HeroArmsArt.cheer(cheer, at: 1.95) == 0)
        #expect(abs(CSSCurve.easeOut(0.5) - 0.6847) < 0.001)
        #expect(abs(CSSCurve.easeInOut(0.5) - 0.5) < 1e-6)
    }
}
