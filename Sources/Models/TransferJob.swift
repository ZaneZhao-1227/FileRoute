import Foundation

struct TransferJob {
    let source: URL
    let originalPath: URL
    let stamp: FileStamp?
    let parent: String?
    init(_ url: URL) {
        source = url
        originalPath = URL(fileURLWithPath: url.path, isDirectory: url.hasDirectoryPath)
        stamp = FileStamp(url)
        parent = FileStamp(url.deletingLastPathComponent())?.identity
    }
}
struct UndoEntry {
    let job: TransferJob
    let output: URL
    let snapshot: FileSnapshot
    let target: FolderItem
}
