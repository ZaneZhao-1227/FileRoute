import AppKit
import Combine
import ServiceManagement

@MainActor
final class AppController: NSObject, NSApplicationDelegate, ObservableObject {
    let store = FolderStore()
    @Published var mode = RouteMode(rawValue: UserDefaults.standard.string(forKey: "routeMode") ?? "") ?? .move {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "routeMode") }
    }
    private let toast = ToastPresenter()
    private let retryAccess = ScopedAccess()
    private lazy var history = UndoService(store: store, toast: toast)
    private lazy var drag = DragMonitor(store: store, controller: self)
    private var failures: [TransferJob] = []
    private var failedTarget: FolderItem?
    private var retryExtendsUndo = false
    private var failedMode = RouteMode.move
    @Published private(set) var details = ""
    @Published private(set) var retryCount = 0
    @Published private(set) var undoCount = 0
    @Published private(set) var progress = ""
    @Published private(set) var login = SMAppService.mainApp.status == .enabled
    @Published private(set) var busy = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        toast.onUndo = { [weak self] in self?.undo() }
        drag.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        drag.stop()
        toast.hide()
        history.replace(with: [])
        retryAccess.release()
    }

    func dismissToast() { toast.hide() }

    func grantRestoreAccess() {
        guard !busy else { return }
        history.grantRestoreAccess()
    }

    func forgetGrants() { history.forgetGrants() }

    func accept(_ source: [URL], target: FolderItem, action: RouteMode) -> Bool {
        guard !busy else { return false }
        busy = true
        let access = ScopedAccess()
        access.replace(with: source)
        Task { @MainActor in
            drag.hide()
            defer {
                access.release()
                busy = false
            }
            if action == .move && !TransferService.confirmCloudMove(source, target) { return }
            var seen = Set<String>()
            let jobs = source.filter { seen.insert($0.standardizedFileURL.path).inserted }.map { TransferJob($0) }
            await batch(jobs, target: target, action: action, retrying: false)
        }
        return true
    }

    private func batch(_ jobs: [TransferJob], target: FolderItem, action: RouteMode, retrying: Bool) async {
        var lines: [String] = []
        var failed: [TransferJob] = []
        var receipts: [UndoEntry] = []
        var completed = 0
        var skipped = 0
        for (index, job) in jobs.enumerated() {
            progress = "\(action.rawValue)中 \(index + 1)/\(jobs.count)"
            let label = job.source.lastPathComponent
            let result = await TransferService.transfer(job, target, action)
            switch result {
            case let .success(url, snapshot):
                completed += 1
                var line = "已\(action.rawValue) · \(label) → \(url.path)"
                if action == .move {
                    if let snapshot {
                        receipts.append(UndoEntry(job: job, output: url, snapshot: snapshot, target: target))
                    } else {
                        line += "\n无法核对移动后的状态，请在 Finder 检查，不能自动撤销。"
                    }
                }
                lines.append(line)
            case let .skipped(reason):
                skipped += 1
                lines.append("跳过 · \(label) · \(reason)")
            case let .failed(reason):
                failed.append(job)
                lines.append("失败 · \(label) · \(reason)")
            }
        }
        if action == .move && completed > 0 {
            history.replace(with: receipts, append: retrying && retryExtendsUndo)
            undoCount = history.entries.count
        }
        retryExtendsUndo = action == .move && (completed > 0 || (retrying && retryExtendsUndo))
        retryAccess.replace(with: failed.map { $0.source })
        failures = failed
        failedTarget = failed.isEmpty ? nil : target
        failedMode = action
        retryCount = failed.count
        progress = ""
        let summary = "已\(action.rawValue) \(completed) 项 · 跳过 \(skipped) · 失败 \(failed.count)"
        details = ([summary] + lines).joined(separator: "\n\n")
        if failed.isEmpty && skipped == 0 && (action == .copy || receipts.count == completed) {
            toast.show("已\(action.rawValue) \(completed) 项到「\(target.displayName)」", canUndo: action == .move)
        } else {
            if action == .move && !receipts.isEmpty {
                toast.show("部分已移动，点菜单查看结果", canUndo: true, warning: true)
            } else {
                Dialogs.report(details)
            }
        }
    }

    func retry() {
        guard !busy, !failures.isEmpty, let prior = failedTarget else { return }
        store.reload()
        guard let target = store.folders.first(where: { $0.id == prior.id }),
              FolderAccess.matches(target, prior) else {
            Dialogs.report("目标已变化或离线，请恢复原位置后再试。")
            return
        }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            if failedMode == .move && !TransferService.confirmCloudMove(failures.map(\.source), target) { return }
            await batch(failures, target: target, action: failedMode, retrying: true)
        }
    }

    func showDetails() { Dialogs.report(details) }

    func undo() {
        guard !busy, !history.entries.isEmpty else { return }
        busy = true
        toast.hide()
        print("[FileRoute] 开始恢复", history.entries.count)
        toast.show("正在移回原位置…", canUndo: false)
        Task { @MainActor in
            defer { busy = false; progress = "" }
            var errors: [String] = []
            var remaining: [UndoEntry] = []
            var lines: [String] = []
            for (index, entry) in history.entries.reversed().enumerated() {
                progress = "撤销中 \(index + 1)/\(history.entries.count)"
                if let reason = await history.restore(entry) {
                    errors.append(reason)
                    remaining.append(entry)
                    lines.append("未撤销 · " + entry.output.lastPathComponent + " · " + reason)
                } else {
                    lines.append("已恢复 · " + entry.job.originalPath.path)
                }
            }
            history.replace(with: Array(remaining.reversed()))
            undoCount = history.entries.count
            details = lines.joined(separator: "\n\n")
            print("[FileRoute] 恢复完成，未恢复", remaining.count)
            if let reason = errors.first {
                toast.show(reason, canUndo: false, warning: true)
            } else {
                toast.show("已移回原位置", canUndo: false)
            }
        }
    }

    func toggleLogin() {
        Task { @MainActor in
            let service = SMAppService.mainApp
            do {
                if service.status == .enabled { try await service.unregister() }
                else if service.status != .requiresApproval { try service.register() }
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            } catch { Dialogs.report("请检查应用安装位置及登录项权限。\n" + error.localizedDescription) }
            login = service.status == .enabled
        }
    }

}
