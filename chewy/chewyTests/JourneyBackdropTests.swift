import CoreGraphics
import Foundation
import Testing

@testable import chewy

/// A stop of the journey draws its own ground, as the story «Путешествие · Живой лагерь» does.
/// prototype/src/core/journey-backdrop.test.mjs checks the numbers against the story's code.
struct JourneyBackdropTests {
    private let design = StoryDesign.current
    private var journey: StoryDesign.Journey { design.journey }

    @Test func theCampShowsTheStopOfTheRouteOrOfAChosenTrail() {
        #expect(design.journeyStop(for: nil, current: 7) == 7)
        #expect(design.journeyStop(for: "world-auto", current: 7) == 7)
        // A trail of a biome from the backpack starts at its first stop.
        #expect(design.journeyStop(for: "world-forest", current: 7) == 0)
        #expect(design.journeyStop(for: "world-lake", current: 7) == 3)
        #expect(design.journeyStop(for: "world-snow", current: 7) == 24)
        #expect(design.journeyStop(for: "world-nowhere", current: 7) == nil)
        // A scenery or a picture is not a stop.
        #expect(design.journeyStop(for: "scenery-01-lake", current: 7) == nil)
        #expect(design.journeyStop(for: "variant-quiet-lake", current: 7) == nil)
    }

    @Test func everyThirdStopHasTheSameVariant() {
        #expect(design.stops.count == 27)
        #expect(design.stops.indices.map(journey.variant(ofStop:)) == design.stops.indices.map { $0 % 3 })
    }

    @Test func theSkyMeetsTheSkylineOfTheBiome() {
        #expect(journey.skyline(of: "snow") == 192 && journey.skyline(of: "alpine") == 192)
        #expect(journey.skyline(of: "coast") == 342)
        #expect(journey.skyline(of: "forest") == 269 && journey.skyline(of: "canyon") == 269)
    }

    @Test func theTimeOfDayDimsTheGroundOfAStop() throws {
        #expect(journey.tint(at: .morning) == nil && journey.tint(at: .day) == nil)
        let evening = try #require(journey.tint(at: .evening))
        let night = try #require(journey.tint(at: .night))
        #expect(evening.steps.map(\.kind) == [.brightness, .sepia])
        // At a stop the night is lighter than over a scenery: brightness(.62) instead of (.49).
        #expect(night.steps.first?.amount == 0.62)
        #expect(night != design.backdrop.tint("backdrop", at: .night))
    }

    @Test func theFireLightsChewyAndTheSupplies() throws {
        let light = journey.firelight
        #expect(Set(light.pieces.keys) == ["hero", "provisions"])
        for (zone, lit) in light.pieces {
            #expect(CampTint(lit.filter) != nil, "\(zone)")
            #expect(lit.shadow.count == 3, "\(zone)")
        }
        // The light falls from the fire: on Chewy's right side, on the left of the supplies.
        #expect(try #require(light.pieces["hero"]).shadow[0] > 0)
        #expect(try #require(light.pieces["provisions"]).shadow[0] < 0)
    }

    @Test func eachBiomeCarriesItsOwnAir() {
        func air(_ biome: String, _ phase: CampPhase) -> JourneyAir { JourneyAir(biome: biome, variant: 0, phase: phase) }
        #expect(air("snow", .day).carries && !air("snow", .day).birds)
        #expect(air("grove", .day).carries && air("grove", .day).birds)
        #expect(!air("forest", .day).carries && air("forest", .day).birds)
        // Fireflies come out at night by the water, in the meadow and in the woods; birds sleep.
        for biome in ["lake", "meadow", "forest", "mushroom"] {
            #expect(air(biome, .night).carries && !air(biome, .night).birds, "\(biome)")
        }
        for biome in ["coast", "canyon", "alpine"] { #expect(!air(biome, .night).carries, "\(biome)") }
    }

    @Test func theBirdsCrossTheSkyAsTheKeyframesSay() {
        #expect(JourneyAir.flight(at: 0) == CGSize(width: -155, height: 16))
        let middle = JourneyAir.flight(at: 14.5)
        #expect(abs(middle.width - 212.5) < 1e-9 && abs(middle.height + 19.5) < 1e-9)
        // The next flock comes from the same side.
        #expect(JourneyAir.flight(at: 29) == JourneyAir.flight(at: 0))
        // The page they are drawn on holds them with their lines: three birds between 59 and 130.
        let room = JourneyAir.flockRoom
        #expect(room.contains(CGRect(x: 58, y: 115, width: 73, height: 47)) && room.width < 90 && room.height < 60)
    }

    @Test func leavesFallAndFirefliesHoverAsTheKeyframesSay() {
        func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }
        let start = JourneyAir.fall(0)
        let middle = JourneyAir.fall(0.5)
        let end = JourneyAir.fall(1)
        #expect(near(start.opacity, 0) && near(start.x, 0) && near(start.y, 0) && near(start.turn, 0))
        #expect(near(JourneyAir.fall(0.2).opacity, 0.85) && near(JourneyAir.fall(0.75).opacity, 0.85))
        #expect(near(middle.x, -26) && near(middle.y, 75) && near(middle.turn, 100))
        #expect(near(end.opacity, 0) && near(end.x, 16) && near(end.y, 160) && near(end.turn, 260))
        let rest = JourneyAir.fly(0)
        let high = JourneyAir.fly(0.5)
        let last = JourneyAir.fly(1)
        #expect(near(rest.opacity, 0.15) && near(rest.x, 0) && near(rest.y, 0))
        #expect(near(high.opacity, 1) && near(high.x, 12) && near(high.y, -19))
        #expect(near(last.opacity, 0.2) && near(last.x, -9) && near(last.y, -27))
        // Eased: a quarter of the way it has gone less than a quarter of the distance up.
        #expect(JourneyAir.fly(0.125).x < 12 * 0.25)
    }
}
