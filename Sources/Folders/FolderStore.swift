import AppKit
import Combine

@MainActor
final class FolderStore: ObservableObject {
    @Published private(set) var folders: [FolderItem] = []
    @Published private(set) var loadError: String?

    init() {
        reload()
    }

    func reload() {
        do {
            let source = try FolderStorage.load()
            let items = source.records.map { FolderAccess.resolve($0) }
            let records = items.map(\.record)
            if source.migrate || records != source.records {
                try FolderStorage.save(records)
            }
            folders = items
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    func title(for item: FolderItem) -> String {
        var title = item.displayName
        if folders.contains(where: { $0.id != item.id && $0.displayName == item.displayName }) {
            if let path = item.record.lastKnownPath {
                title += " · " + path
            } else {
                title += " · " + String(item.id.uuidString.prefix(6))
            }
        }
        if item.status != .available { title += "（\(item.status.rawValue)）" }
        if item.needsRenewal { title += "（书签待更新）" }
        return title
    }

    private func commit(_ items: [FolderItem]) {
        guard loadError == nil else { return }
        do {
            try FolderStorage.save(items.map(\.record))
            folders = items
        } catch {
            message("无法保存更改", error.localizedDescription)
        }
    }

    private func alert(_ title: String, _ detail: String) -> NSAlert {
        Dialogs.activate()
        let dialog = NSAlert()
        dialog.messageText = title
        dialog.informativeText = detail
        return dialog
    }

    private func message(_ title: String, _ detail: String) {
        let dialog = alert(title, detail)
        dialog.addButton(withTitle: "好")
        dialog.runModal()
    }

    private func confirm(_ title: String, _ detail: String, _ action: String) -> Bool {
        let dialog = alert(title, detail)
        dialog.addButton(withTitle: action)
        dialog.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        return dialog.runModal() == .alertFirstButtonReturn
    }

    func chooseFolder(replacing id: UUID? = nil) {
        guard loadError == nil else { return }
        let panel = NSOpenPanel()
        panel.title = id == nil ? "添加归档位置" : "重新授权归档位置"
        panel.prompt = id == nil ? "添加" : "选择"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        Dialogs.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        do {
            let data = try FolderAccess.bookmark(for: url)
            let record = FolderRecord(bookmark: data, name: url.lastPathComponent)
            let candidate = FolderAccess.resolve(record)
            guard candidate.canOpen else { throw RouteError.cannotAccess }
            reload()
            guard loadError == nil else { return }
            var next = folders
            if let existing = next.first(where: {
                $0.id != id && FolderAccess.matches($0, candidate)
            }) {
                message("该文件夹已添加", "已有归档位置「\(existing.displayName)」。")
                return
            }

            if next.contains(where: {
                $0.id != id && $0.url == nil &&
                $0.record.lastKnownPath == candidate.record.lastKnownPath
            }) {
                message("可能已有相同位置", "请从对应的失效记录中选择「重新授权…」。")
                return
            }

            if let id {
                guard let index = next.firstIndex(where: { $0.id == id }) else { return }
                let old = next[index]
                let oldPath = old.record.lastKnownPath ?? "原路径未知"
                let detail = "归档位置：\(old.displayName)\n原位置：\(oldPath)\n新位置：\(url.path)\n更新后将使用新选择的目录。"
                guard confirm("确认更新归档位置？", detail, "更新授权") else { return }
                next[index] = replacement(old, using: candidate)
            } else {
                if next.contains(where: { $0.url == nil && $0.record.lastKnownPath == nil }) {
                    guard confirm("有旧位置无法核对", "请确认没有重复。若要恢复旧记录，请取消并使用「重新授权…」。", "仍然添加") else { return }
                }
                next.append(candidate)
            }
            commit(next)
        } catch {
            message("无法添加或更新目录", error.localizedDescription)
        }
    }

    private func replacement(_ old: FolderItem, using candidate: FolderItem) -> FolderItem {
        var updated = candidate
        var record = old.record
        record.bookmark = candidate.record.bookmark
        record.lastKnownPath = candidate.record.lastKnownPath
        record.lastKnownName = candidate.record.lastKnownName
        updated.record = record
        return updated
    }

    func rename(_ item: FolderItem) {
        let path = item.record.lastKnownPath ?? "原路径未知"
        let dialog = alert("编辑显示名称", "\(path)\n留空可恢复原文件夹名称。")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = item.record.lastKnownName
        field.stringValue = item.record.customName ?? ""
        dialog.accessoryView = field
        dialog.addButton(withTitle: "保存")
        dialog.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        dialog.window.initialFirstResponder = field
        guard dialog.runModal() == .alertFirstButtonReturn else { return }
        let value = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        var next = folders
        guard let index = next.firstIndex(where: { $0.id == item.id }) else { return }
        next[index].record.customName = value.isEmpty ? nil : value
        commit(next)
    }

    func shift(_ id: UUID, by delta: Int) {
        guard let index = folders.firstIndex(where: { $0.id == id }),
              folders.indices.contains(index + delta) else { return }
        var next = folders
        next.swapAt(index, index + delta)
        commit(next)
    }

    func remove(_ id: UUID) {
        commit(folders.filter { $0.id != id })
    }

    func open(_ id: UUID) {
        reload()
        guard loadError == nil else { return }
        guard let item = folders.first(where: { $0.id == id }), let url = item.url else {
            message("位置不可用", "请连接磁盘，或从菜单中重新授权。")
            return
        }
        do {
            try FolderAccess.withAccess(url) {
                guard NSWorkspace.shared.open(url) else { throw RouteError.cannotOpen }
            }
        } catch {
            message("打开失败", error.localizedDescription)
        }
    }
}
