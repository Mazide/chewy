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

        // The supplies stand in a wider room of their own; the lantern, now another look, keeps the zone's.
        let basket = try #require(design.components.first { $0.zone == "provisions" })
        #expect(basket.id == "provisions-basket")
        let lantern = try #require(design.alternatives.first { $0.id == "lantern" })
        let light = try #require(design.room("provisions", of: lantern, in: phone))
        #expect(abs(light.width - phone.width * 0.09) < 0.01)
        #expect(abs(light.midX - phone.width * 0.82) < 0.01)
        #expect(abs(light.maxY - phone.height * 0.57) < 0.01)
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
