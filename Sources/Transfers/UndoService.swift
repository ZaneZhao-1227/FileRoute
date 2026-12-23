import AppKit
import Darwin

@MainActor
final class UndoService {
    private let store: FolderStore
    private let toast: ToastPresenter
    private(set) var entries: [UndoEntry] = []
    private let scopes = ScopedAccess()

    init(store: FolderStore, toast: ToastPresenter) {
        self.store = store
        self.toast = toast
    }

    func replace(with receipts: [UndoEntry], append: Bool = false) {
        if !append { entries.removeAll() }
        entries.append(contentsOf: receipts)
        scopes.replace(with: entries.map { $0.job.source })
    }

    private let restoreKey = "FileRoute.restoreFolders.v1"

    private var grants: [String: Data] {
        UserDefaults.standard.dictionary(forKey: restoreKey) as? [String: Data] ?? [:]
    }

    func grantRestoreAccess() {
        Dialogs.activate()
        let picker = NSOpenPanel()
        picker.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.allowsMultipleSelection = false
        picker.message = "选择桌面或其他原文件夹，供 FileRoute 直接撤销移动。"
        picker.prompt = "允许恢复"
        guard picker.runModal() == .OK, let folder = picker.url else { return }
        defer { folder.stopAccessingSecurityScopedResource() }
        do {
            var bookmarks = grants
            bookmarks[folder.standardizedFileURL.path] = try FolderAccess.bookmark(for: folder)
            UserDefaults.standard.set(bookmarks, forKey: restoreKey)
            toast.show("已授权「\(folder.lastPathComponent)」，可再次撤销", canUndo: !entries.isEmpty)
        } catch {
            toast.show("未保存授权，请检查文件夹读写权限", canUndo: false, warning: true)
        }
    }

    func forgetGrants() {
        UserDefaults.standard.removeObject(forKey: restoreKey)
        toast.show("已清除单独保存的撤销授权", canUndo: false)
    }

    private func restoreFolder(_ parent: URL) -> URL {
        let path = parent.standardizedFileURL.path
        let existing = store.folders.first { $0.record.lastKnownPath == path }?.record.bookmark
        let saved = grants
        let resolved = parent.resolvingSymlinksInPath().standardizedFileURL.path
        let alias = saved.first { pair in
            URL(fileURLWithPath: pair.key, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL.path == resolved
        }?.value
        guard let data = saved[path] ?? existing ?? alias else { return parent }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data,
                                 options: [.withSecurityScope, .withoutUI, .withoutMounting],
                                 relativeTo: nil, bookmarkDataIsStale: &stale),
              url.standardizedFileURL.path == path ||
                url.resolvingSymlinksInPath().standardizedFileURL.path == resolved else { return parent }
        return url
    }

    func restore(_ entry: UndoEntry) async -> String? {
        let current = FolderAccess.resolve(entry.target.record)
        guard let directory = current.url, current.status == .available,
              FolderAccess.matches(current, entry.target),
              directory.standardizedFileURL.path == entry.output.deletingLastPathComponent().standardizedFileURL.path,
              directory.startAccessingSecurityScopedResource() else {
            return "归档位置已变化或不可用，请检查磁盘和权限。"
        }
        defer { directory.stopAccessingSecurityScopedResource() }
        let parent = entry.job.originalPath.deletingLastPathComponent()
        let granted = restoreFolder(parent)
        let scoped = granted.startAccessingSecurityScopedResource()
        defer { if scoped { granted.stopAccessingSecurityScopedResource() } }
        let original = granted.appendingPathComponent(entry.job.originalPath.lastPathComponent,
                                                       isDirectory: entry.snapshot.root.folder)
        guard let folder = FileStamp(granted) else {
            return "无法访问原位置，请在菜单中选择「授权原文件夹…」后再撤销。"
        }
        guard folder.folder,
              entry.job.parent == nil || folder.identity == entry.job.parent else {
            return "原文件夹不存在或已被替换。"
        }
        let output = directory.appendingPathComponent(entry.output.lastPathComponent, isDirectory: entry.snapshot.root.folder)
        let snapshot = entry.snapshot
        return await Task.detached(priority: .userInitiated) { () -> String? in
            if FileManager.default.fileExists(atPath: original.path) { return "原位置已有同名项目。" }
            do {
                let code = try FileTransfer.moveExclusive(output, to: original, expected: snapshot.root,
                                                      parentID: folder.identity, tree: snapshot)
                switch code {
                case 0:
                    if let restored = FileStamp(original), restored.identity != snapshot.root.identity {
                        return "原位置的项目已变化，请在 Finder 核对。"
                    }
                    return nil
                case EEXIST: return "原位置已被占用。"
                case EACCES, EPERM: return "请从菜单授权原文件夹后再次撤销。"
                case EAGAIN: return "项目已更改或被替换，请到 Finder 检查。"
                default: return NSError(domain: NSPOSIXErrorDomain, code: Int(code)).localizedDescription
                }
            } catch {
                let e = error as NSError
                print("[FileRoute] undo error", e.domain, e.code)
                if (e.domain == NSCocoaErrorDomain && [257, 513].contains(e.code)) ||
                    (e.domain == NSPOSIXErrorDomain && [1, 13].contains(e.code)) {
                    return "请在菜单「撤销权限」中授权原文件夹。"
                }
                return error.localizedDescription
            }
        }.value
    }

}
