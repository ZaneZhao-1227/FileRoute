import Foundation

@MainActor
enum FolderStorage {
    static let legacyKey = "savedFolders"
    static let currentKey = "savedFoldersV2"

    static func load(defaults: UserDefaults = .standard) throws -> (records: [FolderRecord], migrate: Bool) {
        if let object = defaults.object(forKey: currentKey) {
            guard let data = object as? Data else { throw RouteError.invalidStore }
            let records = try JSONDecoder().decode([FolderRecord].self, from: data)
            guard Set(records.map(\.id)).count == records.count else {
                throw RouteError.invalidStore
            }
            return (records, false)
        }
        guard let old = defaults.object(forKey: legacyKey) else {
            return ([], false)
        }
        guard let bookmarks = old as? [Data] else { throw RouteError.invalidStore }
        let records = bookmarks.enumerated().map { index, data in
            FolderRecord(bookmark: data, name: "旧归档位置 \(index + 1)")
        }
        return (records, true)
    }

    static func save(_ records: [FolderRecord], defaults: UserDefaults = .standard) throws {
        let data = try JSONEncoder().encode(records)
        let previous = defaults.object(forKey: currentKey)
        defaults.set(data, forKey: currentKey)
        guard let saved = defaults.data(forKey: currentKey),
              let verified = try? JSONDecoder().decode([FolderRecord].self, from: saved),
              verified == records else {
            if let previous {
                defaults.set(previous, forKey: currentKey)
            } else {
                defaults.removeObject(forKey: currentKey)
            }
            throw RouteError.failedVerification
        }
    }
}
