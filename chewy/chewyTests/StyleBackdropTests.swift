import CoreGraphics
import SwiftUI
import Testing
import UIKit

@testable import chewy

/// The camp backdrop of style v1 and the light of the time of day, as the story «B · В стиле Чуви»
/// draws them. prototype/src/core/camp-backdrop.test.mjs checks the numbers against the story's code.
@MainActor struct StyleBackdropTests {
    private let backdrop = StoryDesign.current.backdrop

    @Test func everySceneHasItsPlates() {
        #expect(backdrop.horizons.count == 8)
        for scene in backdrop.horizons.keys {
            #expect(UIImage(named: "v1-terrain-" + scene) != nil, "\(scene)")
            #expect(UIImage(named: "v1-ground-" + scene) != nil, "\(scene)")
            // The lake plate is whole: it has no details of its own.
            #expect((UIImage(named: "v1-details-" + scene) != nil) == (scene != "01-lake"), "\(scene)")
        }
    }

    @Test func aBackgroundShowsItsScene() {
        #expect(backdrop.scene(of: "scenery-04-coast") == "04-coast")
        #expect(backdrop.scene(of: "world-forest") == "08-conifers")
        #expect(backdrop.scene(of: "world-canyon") == "06-desert")
        // Style v1 has no plate for these yet; they keep their own pictures.
        #expect(backdrop.scene(of: "world-mushroom") == nil)
        #expect(backdrop.scene(of: "world-snow") == nil)
        #expect(backdrop.scene(of: "variant-quiet-lake") == nil)
        for scene in backdrop.biomes.values { #expect(backdrop.horizons[scene] != nil, "\(scene)") }
        for stop in StoryDesign.current.stops {
            let background = "world-" + stop.biome
            #expect(backdrop.scene(of: background) != nil || UIImage(named: background) != nil, "\(stop.name)")
        }
    }

    @Test func thePhaseFollowsTheHourAsInTheStory() {
        let phases = (0..<24).map(CampPhase.init(hour:))
        #expect(phases[5] == .night && phases[6] == .morning && phases[9] == .morning)
        #expect(phases[10] == .day && phases[16] == .day && phases[17] == .evening)
        #expect(phases[20] == .evening && phases[21] == .night && phases[23] == .night)
    }

    @Test func everyFilterOfTheStoryIsRead() throws {
        for (layer, phases) in backdrop.tints {
            for (phase, css) in phases { #expect(CampTint(css) != nil, "\(layer) \(phase): \(css)") }
        }
        let evening = try #require(CampTint("brightness(.87) sepia(.14)"))
        #expect(evening.steps == [.init(kind: .brightness, amount: 0.87), .init(kind: .sepia, amount: 0.14)])
        #expect(CampTint("blur(2px)") == nil)
        #expect(backdrop.tint("backdrop", at: .day) == nil)
        #expect(backdrop.tint("pieces", at: .morning) != nil)
    }

    private struct Colour: Equatable, CustomStringConvertible {
        let red, green, blue: Int
        var description: String { "(\(red), \(green), \(blue))" }
        func near(_ other: [Int], by tolerance: Int = 2) -> Bool {
            abs(red - other[0]) <= tolerance && abs(green - other[1]) <= tolerance && abs(blue - other[2]) <= tolerance
        }
    }

    /// A colour filled through a tinted canvas, the way the drawings of the camp are drawn,
    /// or through its Core Graphics proxy, the way the hero's vector pages are.
    private func tinted(_ css: String, _ rgb: [Int], throughCoreGraphics: Bool = false) throws -> Colour {
        let tint = try #require(CampTint(css))
        let colour = Color(red: Double(rgb[0]) / 255, green: Double(rgb[1]) / 255, blue: Double(rgb[2]) / 255)
        let renderer = ImageRenderer(
            content: Canvas { context, size in
                var context = context
                context.tint(tint)
                if throughCoreGraphics {
                    context.withCGContext { cg in
                        cg.setFillColor(UIColor(colour).cgColor)
                        cg.fill(CGRect(origin: .zero, size: size))
                    }
                } else {
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colour))
                }
            }.frame(width: 4, height: 4))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = try #require(
            CGContext(
                data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: -2, y: -2, width: image.width, height: image.height))
        return Colour(red: Int(bytes[0]), green: Int(bytes[1]), blue: Int(bytes[2]))
    }

    /// Chromium's own colours for these filters (CSS `filter` on a plain colour).
    private let browser: [(String, [[Int]])] = [
        ("brightness(.87) sepia(.14)", [[172, 110, 60], [60, 80, 122], [218, 211, 191]]),
        ("brightness(.49) saturate(.66)", [[87, 61, 42], [34, 44, 63], [117, 116, 110]]),
        ("sepia(.07) brightness(1.02)", [[203, 125, 66], [66, 93, 148], [250, 244, 224]]),
        ("sepia(.15) brightness(.88)", [[174, 111, 62], [61, 82, 123], [221, 214, 194]]),
        ("brightness(.62) saturate(.75)", [[114, 76, 48], [42, 55, 83], [148, 146, 139]]),
    ]
    private let colours = [[200, 120, 60], [60, 90, 150], [240, 236, 220]]

    @Test func theLightOfTheDayTintsAsTheBrowserDoes() throws {
        for (css, expected) in browser {
            for (rgb, want) in zip(colours, expected) {
                let got = try tinted(css, rgb)
                #expect(got.near(want), "\(css) on \(rgb): \(got), browser \(want)")
            }
        }
    }

    @Test func theHerosVectorPagesTakeTheSameLight() throws {
        let (css, expected) = browser[4]
        let got = try tinted(css, colours[0], throughCoreGraphics: true)
        #expect(got.near(expected[0]), "\(got), browser \(expected[0])")
    }

    @Test func cloudsEaseBackAndForth() {
        #expect(BackdropPainter.easeInOut(0) < 0.001)
        #expect(abs(BackdropPainter.easeInOut(0.5) - 0.5) < 0.001)
        #expect(BackdropPainter.easeInOut(1) > 0.999)
        // cubic-bezier(.42, 0, .58, 1) is slow at its ends.
        #expect(BackdropPainter.easeInOut(0.1) < 0.05)
    }
}
