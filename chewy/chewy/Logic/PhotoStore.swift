import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The person's photos: one JPEG file per photo, next to the saved camp.
/// A file is written before the camp names it, so a meal never points at a missing photo.
nonisolated struct PhotoStore: Sendable {
    /// Longest side of a stored photo, in pixels. Enough to tell products apart, small to send.
    static let side = 1600
    /// Largest stored file. The analysis takes larger photos, but all photos of a meal travel
    /// in one request, and with this size a full entry still fits it.
    static let fileLimit = 2 * 1024 * 1024

    let folder: URL

    func url(of photo: UUID) -> URL { folder.appending(path: photo.uuidString + ".jpg") }

    /// Stores a photo from the camera or the library under the given ID. `false` if it is not an image.
    func add(_ original: Data, as photo: UUID) -> Bool {
        guard let data = Self.prepared(original) else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url(of: photo), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Removes the photos nobody names any more: after a deletion, a correction or a crash.
    func sweep(keeping used: Set<UUID>) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "jpg" {
            guard let photo = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !used.contains(photo)
            else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Pixels of a stored photo for the screen, at most `side` on the longest side.
    func image(of photo: UUID, side: Int) -> CGImage? {
        CGImageSourceCreateWithURL(url(of: photo) as CFURL, nil).flatMap { Self.pixels(of: $0, side: side) }
    }

    /// A smaller upright JPEG without the camera's notes: no place, no device, no time.
    static func prepared(_ original: Data, side: Int = side) -> Data? {
        guard let source = CGImageSourceCreateWithData(original as CFData, nil) else { return nil }
        // A photo of food is far below the limit. Lower quality and then a smaller picture
        // are for the rare one that is full of fine detail.
        for side in [side, side * 2 / 3] {
            guard let image = pixels(of: source, side: side) else { return nil }
            for quality in [0.8, 0.6, 0.4] {
                let data = NSMutableData()
                guard let file = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
                else { return nil }
                // Only the pixels are passed on: the properties of the original stay behind.
                CGImageDestinationAddImage(
                    file, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
                guard CGImageDestinationFinalize(file) else { return nil }
                if data.length <= fileLimit { return data as Data }
            }
        }
        return nil
    }

    /// Never larger than the original. The rotation the camera wrote down is applied to the pixels.
    private static func pixels(of source: CGImageSource, side: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
