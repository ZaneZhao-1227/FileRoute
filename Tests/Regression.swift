import Foundation

private func exercise() throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let target = root.appendingPathComponent("target")
    try fm.createDirectory(at: target, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }
    let src = root.appendingPathComponent("lesson.txt")
    let dst = target.appendingPathComponent("lesson.txt")
    let original = Data("first".utf8)
    let other = Data("second".utf8)
    try original.write(to: src)
    func run(_ input: URL, _ dest: URL, _ moving: Bool, _ keep: Bool = false) throws -> TransferResult {
        try FileTransfer.run(source: input, directory: dest, moving: moving, keepBoth: keep,
                         expected: FileStamp(input)!, parentID: FileStamp(dest)!.identity)
    }
    guard case .success = try run(src, target, false) else { fatalError("copy") }
    precondition(fm.contents(atPath: src.path) == original && fm.contents(atPath: dst.path) == original)
    guard case .skipped = try run(dst, target, true) else { fatalError("same directory") }
    try other.write(to: dst)
    do {
        _ = try run(src, target, true)
        fatalError("conflict")
    } catch let e as CocoaError { precondition(e.code == .fileWriteFileExists) }
    guard case let .success(moved, snap?) = try run(src, target, true, true) else { fatalError("move") }
    precondition(moved.lastPathComponent == "lesson 2.txt" && fm.contents(atPath: dst.path) == other)
    precondition(!fm.fileExists(atPath: src.path) && fm.contents(atPath: moved.path) == original)
    func restore(_ output: URL, _ snapshot: FileSnapshot) throws -> Int32 {
        try FileTransfer.moveExclusive(output, to: src, expected: snapshot.root,
                                   parentID: FileStamp(root)!.identity, tree: snapshot)
    }
    try other.write(to: src)
    let denied = try restore(moved, snap)
    precondition(denied != 0 && fm.contents(atPath: src.path) == other)
    try fm.removeItem(at: src)
    let restored = try restore(moved, snap)
    precondition(restored == 0 && fm.contents(atPath: src.path) == original)
    guard case let .success(next, before?) = try run(src, target, true, true) else { fatalError("second move") }
    try Data("edited after moving".utf8).write(to: next)
    let changed = try restore(next, before)
    precondition(changed != 0 && !fm.fileExists(atPath: src.path))
    let nested = target.appendingPathComponent("nested")
    try fm.createDirectory(at: nested, withIntermediateDirectories: true)
    guard case .skipped = try run(target, nested, false) else { fatalError("recursive copy") }
    let tree = FileSnapshot(target)!
    precondition(tree.stillMatches(target))
    try original.write(to: nested.appendingPathComponent("new.txt"))
    precondition(!tree.stillMatches(target))
    let link = root.appendingPathComponent("alias")
    try fm.createSymbolicLink(at: link, withDestinationURL: dst)
    let rejected = try FileTransfer.check(link, moving: false)
    precondition(rejected != nil)
    print("PASS · 复制、同目录、冲突、保留两份、移动、安全撤销、改动拦截、子目录保护")
}

@MainActor
private func checkStorage() throws {
    let suite = "FileRoute.tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let old = [Data([1]), Data([2])]
    defaults.set(old, forKey: FolderStorage.legacyKey)
    let migration = try FolderStorage.load(defaults: defaults)
    precondition(migration.migrate && migration.records.map(\.bookmark) == old)
    var records = migration.records
    records[0].customName = "微积分"
    records.swapAt(0, 1)
    try FolderStorage.save(records, defaults: defaults)
    let restored = try FolderStorage.load(defaults: defaults)
    precondition(!restored.migrate && restored.records == records)
    precondition(defaults.array(forKey: FolderStorage.legacyKey) as? [Data] == old)
    try FolderStorage.save([], defaults: defaults)
    let empty = try FolderStorage.load(defaults: defaults)
    precondition(empty.records.isEmpty && !empty.migrate)
    let duplicates = try JSONEncoder().encode([records[0], records[0]])
    defaults.set(duplicates, forKey: FolderStorage.currentKey)
    do {
        _ = try FolderStorage.load(defaults: defaults)
        fatalError("Duplicate IDs accepted")
    } catch RouteError.invalidStore {}
    precondition(defaults.data(forKey: FolderStorage.currentKey) == duplicates)
    print("PASS · 迁移、别名、排序、清空、重复 ID 拦截")
}

@main
struct Regression {
    @MainActor static func main() throws {
        try checkStorage()
        try exercise()
    }
}
