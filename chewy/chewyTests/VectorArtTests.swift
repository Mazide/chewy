import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import chewy

/// The drawings of Chewy Art Style v1 come from Storybook as SVG with SMIL motion, and the app draws
/// them itself. Every bundled file must be understood whole, and the motion must follow SMIL as the
/// browser plays it.
@MainActor struct VectorArtTests {
    private static var drawings: [URL] {
        (Bundle.main.urls(forResourcesWithExtension: "svg", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("v1-") }
    }

    @Test func everyDrawingOfTheStyleIsUnderstood() throws {
        #expect(Self.drawings.count >= 201)
        for url in Self.drawings {
            let name = url.deletingPathExtension().lastPathComponent
            let art = try #require(VectorArt(data: Data(contentsOf: url)), "\(name)")
            #expect(art.unsupported.isEmpty, "\(name): \(art.unsupported)")
            #expect(art.moves == (name.hasSuffix("-motion") || name.hasSuffix("-arrive")), "\(name)")
            #expect(art.size.width > 0 && art.size.height > 0, "\(name)")
        }
    }

    @Test func everyStopHasItsGroundAndItStretches() throws {
        let stops = StoryDesign.current.stops
        for index in stops.indices {
            let name = JourneyAir.drawing(ofStop: index)
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "svg"), "\(name)")
            let art = try #require(VectorArt(data: Data(contentsOf: url)), "\(name)")
            #expect(art.unsupported.isEmpty, "\(name): \(art.unsupported)")
            #expect(art.stretches, "\(name)")
            #expect(art.viewBox == CGRect(x: 0, y: 0, width: 390, height: 844), "\(name)")
        }
        // The grass sways wherever it grows: everywhere but on the sand and the snow.
        for index in stops.indices where !["coast", "canyon", "snow"].contains(stops[index].biome) {
            #expect(VectorArt.named(JourneyAir.drawing(ofStop: index))?.moves == true, "\(stops[index].name)")
        }
    }

    @Test func aStretchedDrawingFillsItsFrameAsTheBrowserDoes() throws {
        let svg = """
            <svg viewBox="0 0 10 20" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg">\
            <rect x="0" y="10" width="10" height="10" fill="#ff0000"/></svg>
            """
        let art = try #require(VectorArt(data: Data(svg.utf8)))
        #expect(art.stretches && art.unsupported.isEmpty)
        let fitted = try #require(VectorArt(data: Data(svg.replacingOccurrences(of: " preserveAspectRatio=\"none\"", with: "").utf8)))
        #expect(!fitted.stretches)
        // The lower half of a wide frame is red when it stretches, only a square in its middle when it fits.
        let stretched = Self.redShare(of: art, in: CGSize(width: 40, height: 20))
        let centred = Self.redShare(of: fitted, in: CGSize(width: 40, height: 20))
        #expect(abs(stretched - 0.5) < 0.05)
        #expect(abs(centred - 0.125) < 0.03)
    }

    @Test func aMovingStopDrawsTheSamePictureInRuns() throws {
        for stop in [1, 4, 12, 17] {
            let art = try #require(VectorArt.named("journey-stop-\(stop)"))
            // Runs cover every top element once, in order, and alternate between still and moving.
            #expect(art.runs.count > 1 && art.runs.count <= 4, "\(stop)")
            #expect(art.runs.first?.elements.lowerBound == 0)
            for (run, next) in zip(art.runs, art.runs.dropFirst()) {
                #expect(run.elements.upperBound == next.elements.lowerBound && run.moves != next.moves)
            }
            // Stacked, the runs draw the picture the whole drawing does, at a moment of its motion.
            let size = CGSize(width: 78, height: 169)
            let whole = try #require(Self.pixels(size) { context, size in art.draw(in: context, size: size, at: 1.3) })
            let runs = try #require(
                Self.pixels(size) { context, size in
                    for run in art.runs { art.draw(in: context, size: size, at: 1.3, only: run.elements) }
                })
            #expect(whole == runs, "\(stop)")
        }
    }

    private static func pixels(_ size: CGSize, _ draw: @escaping (GraphicsContext, CGSize) -> Void) -> [UInt8]? {
        let renderer = ImageRenderer(content: Canvas { context, size in draw(context, size) }.frame(width: size.width, height: size.height))
        renderer.scale = 1
        guard let image = renderer.cgImage, let data = image.dataProvider?.data else { return nil }
        return Array(UnsafeBufferPointer(start: CFDataGetBytePtr(data), count: CFDataGetLength(data)))
    }

    private static func redShare(of art: VectorArt, in size: CGSize) -> Double {
        let renderer = ImageRenderer(
            content: Canvas { context, size in art.draw(in: context, size: size, at: nil) }.frame(
                width: size.width, height: size.height))
        renderer.scale = 1
        guard let image = renderer.cgImage, let data = image.dataProvider?.data,
            let bytes = CFDataGetBytePtr(data)
        else { return -1 }
        var red = 0
        for row in 0..<image.height {
            for column in 0..<image.width {
                let pixel = bytes + row * image.bytesPerRow + column * image.bitsPerPixel / 8
                if max(pixel[0], pixel[1], pixel[2], pixel[3]) > 128 { red += 1 }
            }
        }
        return Double(red) / Double(image.width * image.height)
    }

    @Test func everyLookOfTheCampHasItsDrawings() {
        let design = StoryDesign.current
        for piece in design.components + design.alternatives {
            for stage in 0...2 {
                let still = piece.drawing(stage)
                #expect(VectorArt.named(still) != nil, "\(still)")
                #expect(VectorArt.named(still + "-motion") != nil, "\(still)")
                if stage > 0 { #expect(VectorArt.named(still + "-arrive") != nil, "\(still)") }
            }
        }
        let pets = CampShopItem.items.filter { $0.zone == "pet" }
        #expect(pets.count == 6)
        for pet in pets {
            let name = StyleV1.pet(pet.image ?? "")
            #expect(VectorArt.named(name) != nil && VectorArt.named(name + "-motion") != nil, "\(pet.id)")
        }
        for icon in ["map", "notes", "camera", "backpack", "mirror"] {
            #expect(VectorArt.named(StyleV1.icon(icon)) != nil, "\(icon)")
        }
    }

    // MARK: - Drawing as the browser does

    private struct Colour {
        let red, green, blue: Int
        func near(_ r: Int, _ g: Int, _ b: Int, by tolerance: Int = 6) -> Bool {
            abs(red - r) <= tolerance && abs(green - g) <= tolerance && abs(blue - b) <= tolerance
        }
    }

    /// The colour at a point of a 20 × 20 drawing, drawn over white at one pixel per unit.
    private func colour(_ svg: String, at point: (x: Int, y: Int), time: Double? = nil) throws -> Colour {
        let source = #"<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">"# + svg
            + "</svg>"
        let art = try #require(VectorArt(data: Data(source.utf8)))
        #expect(art.unsupported.isEmpty, "\(art.unsupported)")
        let renderer = ImageRenderer(
            content: Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                art.draw(in: context, size: size, at: time)
            }.frame(width: 20, height: 20))
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = try #require(
            CGContext(
                data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(
            image,
            in: CGRect(x: -point.x, y: point.y - image.height + 1, width: image.width, height: image.height))
        return Colour(red: Int(bytes[0]), green: Int(bytes[1]), blue: Int(bytes[2]))
    }

    private let square = ##"<rect width="20" height="20" fill="#ff0000"/>"##

    @Test func aGroupFadesAsAWhole() throws {
        let twice = #"<g opacity=".5">"# + square + square + "</g>"
        #expect(try colour(twice, at: (10, 10)).near(255, 128, 128))
    }

    @Test func aSumMovesInsideTheElementsOwnTransform() throws {
        let moving = #"""
            <rect width="4" height="4" fill="#ff0000" transform="translate(10 10)">
            <animateTransform attributeName="transform" type="translate" values="0 0;-8 0" dur="2s" additive="sum"/>
            </rect>
            """#
        #expect(try colour(moving, at: (8, 12), time: 1).near(255, 0, 0))
        #expect(try colour(moving, at: (12, 12), time: 1).near(255, 255, 255))
        // Without the sum the animation replaces the element's own transform.
        let replacing = moving.replacingOccurrences(of: #" additive="sum""#, with: "")
        #expect(try colour(replacing, at: (8, 12), time: 1).near(255, 255, 255))
        #expect(try colour(replacing, at: (1, 1), time: 1).near(255, 255, 255))
        #expect(try colour(replacing, at: (1, 1), time: 0).near(255, 0, 0))
    }

    @Test func anEndedAnimationHoldsOnlyWhenFrozen() throws {
        let frozen = #"""
            <rect width="20" height="20" fill="#ff0000" opacity="0">
            <animate attributeName="opacity" values="0;1" dur="1s" fill="freeze" repeatCount="1"/>
            </rect>
            """#
        #expect(try colour(frozen, at: (10, 10), time: 3).near(255, 0, 0))
        #expect(try colour(frozen, at: (10, 10), time: 0.5).near(255, 128, 128))
        let removed = frozen.replacingOccurrences(of: "freeze", with: "remove")
        #expect(try colour(removed, at: (10, 10), time: 3).near(255, 255, 255))
        // A still drawing shows the file's own value.
        #expect(try colour(frozen, at: (10, 10)).near(255, 255, 255))
    }

    @Test func aLoopThatBeganEarlierIsAlreadyUnderWay() throws {
        let loop = #"""
            <rect width="20" height="20" fill="#ff0000">
            <animate attributeName="opacity" values="0;0;1" keyTimes="0;.5;1" dur="2s" begin="-1.5s" repeatCount="indefinite"/>
            </rect>
            """#
        #expect(try colour(loop, at: (10, 10), time: 0).near(255, 128, 128))
        #expect(try colour(loop, at: (10, 10), time: 1.25).near(255, 255, 255))
        #expect(try colour(loop, at: (10, 10), time: 2).near(255, 128, 128))
    }

    @Test func pathsMorphAndArcsCloseACircle() throws {
        let circle = ##"<path d="M2 10A8 8 0 1 0 18 10a8 8 0 1 0-16 0Z" fill="#ff0000"/>"##
        #expect(try colour(circle, at: (10, 10)).near(255, 0, 0))
        #expect(try colour(circle, at: (10, 3)).near(255, 0, 0))
        #expect(try colour(circle, at: (1, 1)).near(255, 255, 255))
        let strip = #"""
            <path d="M0 0H4V20H0Z" fill="#ff0000">
            <animate attributeName="d" values="M0 0H4V20H0Z;M16 0H20V20H16Z" dur="1s" fill="freeze"/>
            </path>
            """#
        #expect(try colour(strip, at: (18, 10), time: 2).near(255, 0, 0))
        #expect(try colour(strip, at: (2, 10), time: 2).near(255, 255, 255))
        #expect(try colour(strip, at: (10, 10), time: 0.5).near(255, 0, 0))
    }

    @Test func aGradientSpreadsOverTheShapeItFills() throws {
        let glow = #"""
            <defs><radialGradient id="glow"><stop offset="0" stop-color="#ff0000"/>
            <stop offset="1" stop-color="#ff0000" stop-opacity="0"/></radialGradient></defs>
            <ellipse cx="10" cy="10" rx="10" ry="5" fill="url(#glow)"/>
            """#
        let centre = try colour(glow, at: (10, 10))
        #expect(centre.red > 245 && centre.green < 40)
        // The gradient follows the ellipse: near its edge it has almost faded.
        #expect(try colour(glow, at: (10, 14)).green > 150)
        #expect(try colour(glow, at: (1, 1)).near(255, 255, 255))
    }

    @Test func aClipFollowsItsMovingEdge() throws {
        let unfolding = #"""
            <defs><clipPath id="edge"><rect x="0" y="0" width="5" height="20">
            <animate attributeName="width" values="5;15" dur="1s" fill="freeze"/></rect></clipPath></defs>
            <g clip-path="url(#edge)">
            """# + square + "</g>"
        #expect(try colour(unfolding, at: (10, 10)).near(255, 255, 255))
        #expect(try colour(unfolding, at: (2, 10)).near(255, 0, 0))
        #expect(try colour(unfolding, at: (10, 10), time: 2).near(255, 0, 0))
    }
}
