import Darwin
import Foundation

enum TransferResult: Sendable {
    case success(URL, FileSnapshot?)
    case skipped(String)
    case failed(String)
}

enum FileTransfer {
    nonisolated static func check(_ url: URL, moving: Bool) throws -> String? {
        let info = try url.resourceValues(forKeys: [
            .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .isAliasFileKey,
            .isPackageKey, .volumeIsLocalKey, .isUbiquitousItemKey,
            .ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey
        ])
        if info.isSymbolicLink == true || info.isAliasFile == true { return "暂不支持链接或替身。" }
        if info.isPackage == true { return "暂不支持应用或文件包。" }
        let status = info.ubiquitousItemDownloadingStatus
        if info.isUbiquitousItem == true || status != nil {
            if info.ubiquitousItemIsDownloading == true { return "iCloud 正在下载，请稍后重试。" }
            if status == .notDownloaded { return "请先在 Finder 中下载此 iCloud 项目。" }
            if moving && status == .downloaded {
                return "iCloud 本地版本可能不是最新版，请等同步完成后再移动。"
            }
            if info.isDirectory != true && status != .downloaded && status != .current {
                return "无法确认 iCloud 下载状态，请先在 Finder 中打开文件并重试。"
            }
        } else if info.volumeIsLocal == false {
            return "暂不支持网络卷。"
        }
        if info.isDirectory != true && info.isRegularFile != true {
            return "无法确认文件类型，请在 Finder 中检查。"
        }
        return nil
    }

    nonisolated static func moveExclusive(_ source: URL, to output: URL, expected: FileStamp, parentID: String, tree: FileSnapshot? = nil) throws -> Int32 {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var error: NSError?
        var result: Int32 = EIO
        coordinator.coordinate(writingItemAt: source, options: .forMoving,
                               writingItemAt: output, options: [], error: &error) { old, new in
            guard old.standardizedFileURL.path == source.standardizedFileURL.path,
                  new.standardizedFileURL.path == output.standardizedFileURL.path else {
                result = EAGAIN
                return
            }
            guard FileStamp(new.deletingLastPathComponent())?.identity == parentID,
                  tree?.stillMatches(old) ?? (FileStamp(old) == expected) else {
                result = EAGAIN
                return
            }
            coordinator.item(at: old, willMoveTo: new)
            result = old.withUnsafeFileSystemRepresentation { from in
                new.withUnsafeFileSystemRepresentation { to -> Int32 in
                    guard let from, let to else { return EINVAL }
                    return renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
                }
            }
            if result == 0 {
                coordinator.item(at: old, didMoveTo: new)
            }
        }
        if let error, result != 0 { throw error }
        return result
    }

    nonisolated static func run(source: URL, directory: URL, moving: Bool, keepBoth: Bool, expected: FileStamp, parentID: String) throws -> TransferResult {
        guard FileStamp(source) == expected, FileStamp(directory)?.identity == parentID else {
            return .skipped("文件或归档位置已变化，请重新拖动。")
        }
        let fm = FileManager.default
        if let reason = try check(source, moving: moving) { return .skipped(reason) }
        let isFolder = try source.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
        if isFolder {
            let from = source.resolvingSymlinksInPath().standardizedFileURL
            let to = directory.resolvingSymlinksInPath().standardizedFileURL
            var relationship = FileManager.URLRelationship.other
            try fm.getRelationship(&relationship, ofDirectoryAt: from, toItemAt: to)
            guard relationship == .other, !to.pathComponents.starts(with: from.pathComponents) else {
                return .skipped("不能把文件夹放到自身或子目录。")
            }
            var pending = [source]
            while let folder = pending.popLast() {
                for child in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey]) {
                    if let reason = try check(child, moving: moving) {
                        return .skipped(child.lastPathComponent + " · " + reason)
                    }
                    let values = try child.resourceValues(forKeys: [.isDirectoryKey, .isVolumeKey])
                    if values.isVolume == true { return .skipped("文件夹内包含其他磁盘。") }
                    if values.isDirectory == true { pending.append(child) }
                }
            }
        }
        let parent = source.deletingLastPathComponent()
        let parentInfo = try? parent.resourceValues(forKeys: [.fileResourceIdentifierKey])
        let targetInfo = try directory.resourceValues(forKeys: [.fileResourceIdentifierKey])
        let sourceParentID = parentInfo?.fileResourceIdentifier as? NSObject
        if parent.standardizedFileURL.path == directory.standardizedFileURL.path ||
            sourceParentID?.isEqual(targetInfo.fileResourceIdentifier) == true {
            return .skipped("文件已在此目录。")
        }
        let ext = isFolder ? "" : source.pathExtension
        let stem = isFolder ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
        for n in 1...10000 {
            let name = n == 1 ? source.lastPathComponent : "\(stem) \(n)" + (ext.isEmpty ? "" : "." + ext)
            let output = directory.appendingPathComponent(name, isDirectory: false)
            if fm.fileExists(atPath: output.path) {
                if keepBoth { continue }
                throw CocoaError(.fileWriteFileExists)
            }
            if moving {
                let result = try moveExclusive(source, to: output, expected: expected, parentID: parentID)
                if result == EXDEV { return .skipped("目标位于其他磁盘卷，原件保留。") }
                if result == EPERM || result == EACCES {
                    return .failed("请检查源和目标的读写权限，并重新授权。")
                }
                if result == EEXIST { throw CocoaError(.fileWriteFileExists) }
                guard result == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(result)) }
            } else {
                guard FileStamp(source) == expected, FileStamp(directory)?.identity == parentID else {
                    return .skipped("文件或目录发生变化，请重新拖动。")
                }
                try fm.copyItem(at: source, to: output)
            }
            let snapshot = moving ? FileSnapshot(output) : nil
            return .success(output, snapshot?.root.identity == expected.identity ? snapshot : nil)
        }
        return .skipped("请更改文件名后重试。")
    }
}
