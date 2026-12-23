import AppKit

@MainActor
enum TransferService {
    static func confirmCloudMove(_ sources: [URL], _ target: FolderItem) -> Bool {
        guard let directory = target.url else { return false }
        let active = directory.startAccessingSecurityScopedResource()
        defer { if active { directory.stopAccessingSecurityScopedResource() } }
        let destination = try? directory.resourceValues(forKeys: [.isUbiquitousItemKey])
        if destination?.isUbiquitousItem == true { return true }
        let count = sources.filter { url in
            let info = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
            return info?.isUbiquitousItem == true || info?.ubiquitousItemDownloadingStatus != nil
        }.count
        guard count > 0 else { return true }
        Dialogs.activate()
        let dialog = NSAlert()
        dialog.messageText = "确认移动这批项目？"
        dialog.informativeText = "其中有 \(count) 个 iCloud 项目。移出 iCloud 云盘后，其他设备的云盘也会移除这些项目。原位置不会保留副本。\n\n目标：\(directory.path)"
        dialog.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        dialog.addButton(withTitle: "继续移动")
        return dialog.runModal() == .alertSecondButtonReturn
    }

    static func transfer(_ job: TransferJob, _ target: FolderItem, _ action: RouteMode) async -> TransferResult {
        let source = job.source
        guard let stamp = job.stamp else { return .skipped("无法读取源项目，请检查下载状态或重新拖动。") }
        guard let liveStamp = FileStamp(source) else { return .failed("暂时无法访问源文件，请检查权限后重试。") }
        guard liveStamp == stamp else { return .skipped("源项目已改变，请重新拖动。") }
        let current = FolderAccess.resolve(target.record)
        guard current.status == .available, let directory = current.url,
              FolderAccess.matches(current, target), directory.startAccessingSecurityScopedResource() else {
            return .failed("位置不可用，请检查磁盘或重新授权。")
        }
        defer { directory.stopAccessingSecurityScopedResource() }
        guard let parentID = FileStamp(directory)?.identity else { return .failed("无法确认目标身份。") }
        let moving = action == .move
        let original = try? source.resourceValues(forKeys: [.fileResourceIdentifierKey])
        let identity = original?.fileResourceIdentifier as? NSObject
        var retry = false
        while true {
            do {
                let keep = retry
                let result = try await Task.detached(priority: .userInitiated) {
                    try FileTransfer.run(source: source, directory: directory, moving: moving, keepBoth: keep, expected: stamp, parentID: parentID)
                }.value
                print("[FileRoute] 文件操作已返回")
                return result
            } catch {
                let failure = error as NSError
                if !retry && failure.domain == NSCocoaErrorDomain &&
                    failure.code == CocoaError.Code.fileWriteFileExists.rawValue {
                    Dialogs.activate()
                    let dialog = NSAlert()
                    dialog.messageText = "目标中已有同名文件"
                    dialog.informativeText = source.lastPathComponent + "\n保留两份会为新文件添加编号。"
                    dialog.addButton(withTitle: "取消")
                    dialog.addButton(withTitle: "保留两份")
                    guard dialog.runModal() == .alertSecondButtonReturn else { return .skipped("已取消同名操作。") }
                    guard let identity, let updated = try? source.resourceValues(forKeys: [.fileResourceIdentifierKey]),
                          identity.isEqual(updated.fileResourceIdentifier),
                          FolderAccess.matches(FolderAccess.resolve(target.record), current) else {
                        return .skipped("文件或归档位置已变化，请重新拖动。")
                    }
                    retry = true
                } else {
                    return .failed(error.localizedDescription + " 请检查权限、空间和目录后重试。")
                }
            }
        }
    }

}
