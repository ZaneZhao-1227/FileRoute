import Darwin
import Foundation

struct FileStamp: Equatable, Sendable {
    let identity: String
    let metadata: String
    let version: String
    let folder: Bool

    nonisolated init?(_ url: URL) {
        var data = stat()
        let status = url.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path else { return -1 }
            return lstat(path, &data)
        }
        guard status == 0 else { return nil }
        let type = data.st_mode & mode_t(S_IFMT)
        guard type == mode_t(S_IFDIR) || type == mode_t(S_IFREG) else { return nil }
        folder = type == mode_t(S_IFDIR)
        let birth = data.st_birthtimespec
        let edited = data.st_mtimespec
        let changed = data.st_ctimespec
        identity = "\(data.st_dev):\(data.st_ino):\(birth.tv_sec):\(birth.tv_nsec)"
        version = "\(data.st_size):\(edited.tv_sec):\(edited.tv_nsec)"
        metadata = "\(data.st_size):\(edited.tv_sec):\(edited.tv_nsec):\(changed.tv_sec):\(changed.tv_nsec)"
    }
}

struct FileSnapshot: Sendable, Equatable {
    let root: FileStamp
    let entries: [String: FileStamp]

    nonisolated func stillMatches(_ url: URL) -> Bool {
        guard let now = FileStamp(url), now.identity == root.identity,
              now.version == root.version, now.folder == root.folder else { return false }
        if !root.folder { return true }
        guard let tree = FileSnapshot(url), tree.entries.count == entries.count else { return false }
        return entries.allSatisfy { pair in
            guard let file = tree.entries[pair.key] else { return false }
            return file.identity == pair.value.identity && file.version == pair.value.version
        }
    }

    nonisolated init?(_ url: URL) {
        guard let first = FileStamp(url) else { return nil }
        root = first
        var files: [String: FileStamp] = [:]
        var stack = first.folder ? [url] : []
        while let parent = stack.popLast() {
            guard let children = try? FileManager.default.contentsOfDirectory(
                at: parent, includingPropertiesForKeys: nil
            ) else { return nil }
            for child in children {
                guard let stamp = FileStamp(child) else { return nil }
                files[child.path] = stamp
                if stamp.folder { stack.append(child) }
            }
        }
        guard FileStamp(url) == first else { return nil }
        entries = files
    }
}
