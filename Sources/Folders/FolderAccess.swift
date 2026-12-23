import Foundation

@MainActor
enum FolderAccess {
    static func bookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: .withSecurityScope,
                             includingResourceValuesForKeys: nil,
                             relativeTo: nil)
    }

    static func withAccess<T>(_ url: URL, perform: () throws -> T) throws -> T {
        guard url.startAccessingSecurityScopedResource() else {
            throw RouteError.cannotAccess
        }
        defer { url.stopAccessingSecurityScopedResource() }
        return try perform()
    }

    static func resolve(_ record: FolderRecord) -> FolderItem {
        var item = FolderItem(record: record)
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: record.bookmark,
                              options: [.withSecurityScope, .withoutUI, .withoutMounting],
                              relativeTo: nil,
                              bookmarkDataIsStale: &stale)
            try withAccess(url) {
                let values = try url.resourceValues(forKeys: [
                    .isDirectoryKey, .isReadableKey, .isWritableKey,
                    .fileResourceIdentifierKey, .volumeIsReadOnlyKey
                ])
                guard values.isDirectory == true else { throw RouteError.notFolder }
                guard values.isReadable != false else { throw RouteError.cannotAccess }
                item.url = url
                item.resourceID = values.fileResourceIdentifier as? NSObject
                item.record.lastKnownPath = url.standardizedFileURL.path
                item.record.lastKnownName = url.lastPathComponent
                item.status = (values.isWritable == false || values.volumeIsReadOnly == true)
                    ? .readOnly : .available
                if stale {
                    do {
                        item.record.bookmark = try bookmark(for: url)
                    } catch {
                        item.needsRenewal = true
                    }
                }
            }
        } catch {
            let failure = error as NSError
            let denied = failure.domain == NSCocoaErrorDomain &&
                failure.code == CocoaError.Code.fileReadNoPermission.rawValue
            if case RouteError.cannotAccess = error {
                item.status = .permissionDenied
            } else {
                item.status = denied ? .permissionDenied : .unavailable
            }
        }
        return item
    }

    static func matches(_ a: FolderItem, _ b: FolderItem) -> Bool {
        guard let left = a.url, let right = b.url else { return false }
        if let first = a.resourceID, let second = b.resourceID {
            return first.isEqual(second)
        }
        return left.standardizedFileURL.path == right.standardizedFileURL.path
    }
}
