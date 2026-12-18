import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import chewy

/// A photo file as a camera writes it: pixels plus notes about the place, the device and the time.
func cameraFile(width: Int, height: Int, noise: Bool = false, notes: [CFString: Any] = [:]) -> Data {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    if noise, let pixels = context.data {
        var random = SystemRandomNumberGenerator()
        let bytes = pixels.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * height)
        for index in 0..<context.bytesPerRow * height { bytes[index] = UInt8.random(in: .min ... .max, using: &random) }
    } else {
        context.setFillColor(CGColor(red: 0.8, green: 0.4, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    let data = NSMutableData()
    let file = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(file, context.makeImage()!, notes as CFDictionary)
    CGImageDestinationFinalize(file)
    return data as Data
}

struct PhotoStoreTests {
    private let store = PhotoStore(folder: URL.temporaryDirectory.appending(path: "photos-\(UUID().uuidString)"))

    private func notes(of file: Data) -> [CFString: Any] {
        let source = CGImageSourceCreateWithData(file as CFData, nil)!
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
    }
    private func size(of file: Data) -> [Int] {
        let all = notes(of: file)
        return [all[kCGImagePropertyPixelWidth] as! Int, all[kCGImagePropertyPixelHeight] as! Int]
    }

    @Test func largePhotoIsMadeSmaller() throws {
        let stored = try #require(PhotoStore.prepared(cameraFile(width: 4000, height: 3000)))
        #expect(size(of: stored) == [1600, 1200])
        #expect(stored.starts(with: [0xFF, 0xD8, 0xFF]), "the analysis takes JPEG")
    }
    @Test func smallPhotoKeepsItsSize() throws {
        let stored = try #require(PhotoStore.prepared(cameraFile(width: 640, height: 480)))
        #expect(size(of: stored) == [640, 480])
    }
    @Test func placeDeviceAndTimeAreLeftBehind() throws {
        let original = cameraFile(
            width: 800, height: 600,
            notes: [
                kCGImagePropertyGPSDictionary: [
                    kCGImagePropertyGPSLatitude: 55.75, kCGImagePropertyGPSLatitudeRef: "N",
                    kCGImagePropertyGPSLongitude: 37.61, kCGImagePropertyGPSLongitudeRef: "E",
                ],
                kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "Apple", kCGImagePropertyTIFFModel: "iPhone"],
                kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:17 13:20:00"],
            ])
        let before = notes(of: original)
        #expect(before[kCGImagePropertyGPSDictionary] != nil, "the example file must carry what is removed")
        #expect((before[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel] != nil)

        let after = notes(of: try #require(PhotoStore.prepared(original)))
        #expect(after[kCGImagePropertyGPSDictionary] == nil)
        let device = after[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        #expect(device[kCGImagePropertyTIFFMake] == nil)
        #expect(device[kCGImagePropertyTIFFModel] == nil)
        let shot = after[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        #expect(shot[kCGImagePropertyExifDateTimeOriginal] == nil)
    }
    @Test func photoTakenSidewaysIsStoredUpright() throws {
        // Orientation 6: the camera was held upright, the sensor wrote the picture lying on its side.
        let original = cameraFile(width: 400, height: 200, notes: [kCGImagePropertyOrientation: 6])
        let stored = try #require(PhotoStore.prepared(original))
        #expect(size(of: stored) == [200, 400])
        #expect((notes(of: stored)[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
    }
    @Test func pictureFullOfDetailStillFitsTheAnalysis() throws {
        let stored = try #require(PhotoStore.prepared(cameraFile(width: 2400, height: 2400, noise: true)))
        #expect(stored.count <= PhotoStore.fileLimit)
        #expect(size(of: stored).max()! <= PhotoStore.side)
        // Every photo of a full entry travels in one request, as text a third longer than the files.
        let request = GameConfig.mealPhotos * PhotoStore.fileLimit * 4 / 3
        #expect(request < 18 * 1024 * 1024, "the analysis takes requests up to 18 MiB")
    }
    @Test func notAnImageIsRefused() {
        #expect(PhotoStore.prepared(Data("not a photo".utf8)) == nil)
        #expect(PhotoStore.prepared(Data()) == nil)
        #expect(!store.add(Data("not a photo".utf8), as: UUID()))
        #expect(!FileManager.default.fileExists(atPath: store.folder.path))
    }
    @Test func storesShowsAndSweeps() throws {
        let kept = UUID(), dropped = UUID()
        #expect(store.add(cameraFile(width: 2000, height: 1000), as: kept))
        #expect(store.add(cameraFile(width: 300, height: 300), as: dropped))
        let small = try #require(store.image(of: kept, side: 400))
        #expect(small.width == 400)
        #expect(small.height == 200)
        #expect(store.image(of: UUID(), side: 400) == nil)

        let stranger = store.folder.appending(path: "notes.txt")
        try Data("keep".utf8).write(to: stranger)
        store.sweep(keeping: [kept])
        #expect(FileManager.default.fileExists(atPath: store.url(of: kept).path))
        #expect(!FileManager.default.fileExists(atPath: store.url(of: dropped).path))
        #expect(FileManager.default.fileExists(atPath: stranger.path), "only photos are swept")
    }
    @Test func sweepingWithoutAFolderDoesNothing() {
        store.sweep(keeping: [])
        #expect(!FileManager.default.fileExists(atPath: store.folder.path))
    }
}
