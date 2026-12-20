import CoreGraphics
import Foundation
import Testing

@testable import chewy

/// The camp stands the same in the app and in the Storybook story «B · У костра».
/// `CampSceneCases.json` holds what the story lays out, measured in the browser;
/// the Storybook suite checks its stylesheet against the same file.
struct CampSceneTests {
    private struct Cases: Decodable {
        struct Screen: Decodable {
            let width, height: CGFloat
            let rooms: [String: [CGFloat]]
            let lights: [String: [CGFloat]]
            /// The first three stops of «Путешествие · Живой лагерь», one of each variant.
            let stops: [[String: [CGFloat]]]
            /// Chewy and the pet while Chewy does something: `stop-<n>/<fire>/<activity>`.
            let actions: [String: [String: [CGFloat]]]
        }
        let screens: [Screen]
    }
    private let design = StoryDesign.current
    private let phone = CGSize(width: 402, height: 874)

    @Test func piecesStandWhereTheStoryPutsThem() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("CampSceneCases"))
        #expect(cases.screens.contains { $0.height <= StoryDesign.shortScreen })
        #expect(cases.screens.contains { $0.height > StoryDesign.shortScreen })
        for screen in cases.screens {
            let size = CGSize(width: screen.width, height: screen.height)
            for (zone, expected) in screen.rooms {
                let piece = design.components.first { $0.zone == zone }
                let room = try #require(design.room(zone, of: piece, in: size))
                for (actual, value) in zip([room.minX, room.minY, room.width, room.height], expected) {
                    #expect(abs(actual - value) < 0.5, "\(zone) on a screen \(Int(screen.width)) × \(Int(screen.height))")
                }
            }
        }
    }

    @Test func aStopMovesThePiecesAsTheStoryDoes() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("CampSceneCases"))
        #expect(cases.screens.contains { $0.height <= design.journey.short.height })
        for screen in cases.screens {
            let size = CGSize(width: screen.width, height: screen.height)
            #expect(screen.stops.count == design.journey.places.count)
            for (index, rooms) in screen.stops.enumerated() {
                let variant = design.journey.variant(ofStop: index)
                for (zone, expected) in rooms {
                    let piece = design.components.first { $0.zone == zone }
                    let room = try #require(design.room(zone, of: piece, in: size, stop: variant))
                    for (actual, value) in zip([room.minX, room.minY, room.width, room.height], expected) {
                        #expect(
                            abs(actual - value) < 0.5,
                            "\(zone) at stop \(index + 1) on a screen \(Int(screen.width)) × \(Int(screen.height))")
                    }
                }
            }
        }
        // The garden decor stands where the garden does, at a stop too.
        let garden = try #require(design.room("garden", in: phone, stop: 2))
        let decor = try #require(design.room("gardenDecor", in: phone, stop: 2))
        #expect(abs(garden.maxY - decor.maxY) < 0.01)
    }

    @Test func anActivityPutsChewyAndThePetWhereTheStoryDoes() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("CampSceneCases"))
        for screen in cases.screens {
            let size = CGSize(width: screen.width, height: screen.height)
            #expect(screen.actions.count >= 15)
            for (key, rooms) in screen.actions {
                let parts = key.split(separator: "/").map(String.init)
                let variant = design.journey.variant(ofStop: Int(parts[0].dropFirst("stop-".count))! - 1)
                for (zone, expected) in rooms where ["hero", "pet"].contains(zone) {
                    let room = try #require(design.room(zone, in: size, stop: variant, action: parts[2], fire: parts[1]))
                    for (actual, value) in zip([room.minX, room.minY, room.width, room.height], expected) {
                        #expect(abs(actual - value) < 0.5, "\(zone) in \(key) on \(Int(screen.width)) × \(Int(screen.height))")
                    }
                }
            }
        }
        // Away from a stop an activity moves nothing.
        #expect(design.room("hero", in: phone, action: "warm") == design.room("hero", in: phone))
    }

    @Test func insideTheShelterChewyShowsInItsWindow() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("CampSceneCases"))
        // Chewy rests in a hammock and peeks out of a tent, or sleeps in it.
        let tent = try #require(design.components.first { $0.zone == "workshop" })
        let hammock = try #require(design.alternatives.first { $0.id == "hammock" })
        let inside = design.hero.actions.inside
        var seen = 0
        for screen in cases.screens {
            let size = CGSize(width: screen.width, height: screen.height)
            for (key, rooms) in screen.actions {
                guard let expected = rooms["inside"], let shelter = rooms["workshop"] else { continue }
                let parts = key.split(separator: "/").map(String.init)
                let variant = design.journey.variant(ofStop: Int(parts[0].dropFirst("stop-".count))! - 1)
                let room = try #require(design.room("workshop", of: parts[2] == "rest" ? hammock : tent, in: size, stop: variant))
                for (actual, value) in zip([room.minX, room.minY, room.width, room.height], shelter) {
                    #expect(abs(actual - value) < 0.5, "the shelter in \(key) on \(Int(screen.width))")
                }
                // The story measures the box round the turned window.
                let window = try #require(inside.window(of: parts[2], in: room))
                let turn = inside.turn(of: parts[2]) * .pi / 180
                let box = window.applying(
                    CGAffineTransform(translationX: window.midX, y: window.midY).rotated(by: turn)
                        .translatedBy(x: -window.midX, y: -window.midY))
                for (actual, value) in zip([box.minX, box.minY, box.width, box.height], expected) {
                    #expect(abs(actual - value) < 0.5, "the window in \(key) on \(Int(screen.width))")
                }
                seen += 1
            }
        }
        #expect(seen == 12)
    }

    @Test func anotherLookBringsItsWidthAndStandsOnTheSameGround() throws {
        let wagon = try #require(design.alternatives.first { $0.id == "wagon" })
        let room = try #require(design.room("workshop", of: wagon, in: phone))
        #expect(abs(room.width - phone.width * 0.41) < 0.01)
        #expect(abs(room.midX - phone.width * 0.69) < 0.01)
        #expect(abs(room.maxY - phone.height * 0.48) < 0.01)
        #expect(abs(room.width / room.height - wagon.ratio) < 0.001)

        // A look without a place of its own takes the room of its zone.
        let spit = try #require(design.alternatives.first { $0.id == "vegetable-spit" })
        let fire = try #require(design.room("fuel", of: spit, in: phone))
        #expect(abs(fire.width - phone.width * 0.34) < 0.01)
        #expect(abs(fire.midX - phone.width * 0.54) < 0.01)

        // The supplies stand in a wider room of their own; the shelf stands a little lower than the basket.
        let basket = try #require(design.components.first { $0.zone == "provisions" })
        #expect(basket.id == "provisions-basket")
        let shelf = try #require(design.alternatives.first { $0.id == "provisions-shelf" })
        let shelves = try #require(design.room("provisions", of: shelf, in: phone))
        #expect(abs(shelves.width - phone.width * 0.22) < 0.01)
        #expect(abs(shelves.midX - phone.width * 0.8) < 0.01)
        #expect(abs(shelves.maxY - phone.height * 0.575) < 0.01)
        let supplies = try #require(design.room("provisions", of: basket, in: phone))
        #expect(abs(supplies.maxY - phone.height * 0.57) < 0.01)
    }

    @Test func everyLookHasItsDrawingsAndTheSuppliesHaveFive() {
        let looks = (design.components + design.alternatives).filter { $0.zone == "provisions" }.map(\.id)
        #expect(looks == ["provisions-basket", "provisions-shelf", "provisions-crate", "provisions-sack", "provisions-picnic"])
        for look in design.components + design.alternatives {
            #expect(look.states.count == 3, "\(look.id)")
            for stage in 0..<3 { #expect(VectorArt.named(look.drawing(stage)) != nil, "\(look.drawing(stage))") }
        }
        // No light is a look of the supplies any more: lights only decorate.
        #expect(Set(design.lights.map(\.id)) == CampSave.lights)
        #expect(Set(design.lights.map(\.id)).isDisjoint(with: looks))
    }

    @Test func lightsStandWhereTheStoryPutsThemUp() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("CampSceneCases"))
        for screen in cases.screens {
            let size = CGSize(width: screen.width, height: screen.height)
            #expect(Set(screen.lights.keys) == Set(design.lights.map(\.id)))
            for light in design.lights {
                let room = design.room(of: light, in: size)
                let expected = try #require(screen.lights[light.id])
                for (actual, value) in zip([room.minX, room.minY, room.width, room.height], expected) {
                    #expect(abs(actual - value) < 0.5, "\(light.id) on a screen \(Int(screen.width)) × \(Int(screen.height))")
                }
                #expect(VectorArt.named(StyleV1.piece(light.id, StoryDesign.Light.stage)) != nil, "\(light.id)")
            }
        }
    }

    @Test func aLightStandingForTheSuppliesBecomesDecor() {
        var old = CampSave()
        old.equipment = ["provisions": "paper-lantern", "pet": "variant-frog"]
        let save = old.inCurrentFormat
        #expect(save.equipment == ["light": "paper-lantern", "pet": "variant-frog"])
        #expect(save.light == "paper-lantern")
        #expect(save.campComponents.first { $0.zone == "provisions" }?.id == "provisions-basket")

        // A camp that already has a light keeps it and only loses the old look of the supplies.
        old.equipment = ["provisions": "lantern", "light": "firefly-jar"]
        #expect(old.inCurrentFormat.equipment == ["light": "firefly-jar"])
        old.equipment = ["provisions": "provisions-crate"]
        #expect(old.inCurrentFormat.equipment == ["provisions": "provisions-crate"])
    }

    @Test func widePieceAtTheEdgeStaysOnTheScreen() throws {
        let decor = try #require(design.room("gardenDecor", in: phone))
        #expect(decor.minX >= 0)
        #expect(abs(decor.maxY - phone.height * 0.55) < 0.01)
    }

    @Test func everyPieceOfTheCampHasARoom() {
        for piece in design.components + design.alternatives {
            #expect(design.room(piece.zone, of: piece, in: phone) != nil, "\(piece.id)")
        }
        for zone in ["hero", "pet"] { #expect(design.room(zone, in: phone) != nil, "\(zone)") }
        #expect(design.room("log", in: phone) == nil)
    }
}
