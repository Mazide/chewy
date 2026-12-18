import Foundation

/// Keeps the camp as one versioned JSON file. Every write replaces the whole file atomically.
nonisolated struct CampStore: Sendable {
    nonisolated struct NewerVersion: Error { let version: Int }

    let url: URL
    /// Version 1 of the save. It is read once and left untouched, so it stays as a backup.
    var legacyURL: URL?
    /// The person's photos lie in a folder next to the camp: `chewy-camp.json`, `chewy-camp-photos`.
    var photos: PhotoStore {
        PhotoStore(folder: url.deletingLastPathComponent().appending(
            path: url.deletingPathExtension().lastPathComponent + "-photos"))
    }

    /// Nobody has had this camp yet: there is no file of any version.
    var isNew: Bool {
        ![url, legacyURL].contains { $0.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }
    }

    /// Files that cannot be read throw instead of turning into an empty camp.
    func load() throws -> CampSave {
        if FileManager.default.fileExists(atPath: url.path) {
            nonisolated struct Header: Decodable { let version: Int }
            let data = try Data(contentsOf: url)
            let version = try JSONDecoder().decode(Header.self, from: data).version
            guard version <= CampSave.currentVersion else { throw NewerVersion(version: version) }
            return try JSONDecoder().decode(CampSave.self, from: data).inCurrentFormat
        }
        guard let legacyURL, FileManager.default.fileExists(atPath: legacyURL.path) else { return CampSave() }
        let save = try JSONDecoder().decode(LegacySave.self, from: Data(contentsOf: legacyURL)).migrated()
        try write(save)
        return save
    }

    func write(_ save: CampSave) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(save).write(to: url, options: .atomic)
    }
}
