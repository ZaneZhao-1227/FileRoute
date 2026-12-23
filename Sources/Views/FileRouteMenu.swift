import AppKit
import SwiftUI

@MainActor
struct FileRouteMenu: View {
    @ObservedObject var store: FolderStore
    @ObservedObject var controller: AppController

    var body: some View {
        Group {
            if let reason = store.loadError {
                Text("配置读取失败，已暂停写入")
                Text(reason)
            } else {
                if store.folders.isEmpty {
                    Text("先添加一个常用文件夹")
                }
                ForEach(store.folders) { item in
                    Menu(store.title(for: item)) {
                        if let path = item.record.lastKnownPath {
                            Text(path)
                        }
                        Button("在 Finder 中打开") { store.open(item.id) }
                            .disabled(!item.canOpen)
                        Button("编辑显示名称…") { store.rename(item) }
                        Button("上移") { store.shift(item.id, by: -1) }
                            .disabled(store.folders.first?.id == item.id)
                        Button("下移") { store.shift(item.id, by: 1) }
                            .disabled(store.folders.last?.id == item.id)
                        Button("重新授权…") { store.chooseFolder(replacing: item.id) }
                        Divider()
                        Button("从列表中移除") { store.remove(item.id) }
                    }
                }
                Divider()
                Button("添加文件夹…") { store.chooseFolder() }
            }
            if controller.busy { Text(controller.progress.isEmpty ? "正在处理…" : controller.progress) }
            Button("撤销上次移动（\(controller.undoCount)）") { controller.undo() }
                .disabled(controller.busy || controller.undoCount == 0)
            Button("仅重试失败项（\(controller.retryCount)）") { controller.retry() }
                .disabled(controller.busy || controller.retryCount == 0)
            Button("查看最近结果…") { controller.showDetails() }
                .disabled(controller.details.isEmpty)
            Divider()
            Picker("归档方式", selection: $controller.mode) {
                ForEach(RouteMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            Menu("撤销权限") {
                Button("授权原文件夹…") { controller.grantRestoreAccess() }
                Button("清除撤销授权") { controller.forgetGrants() }
            }.disabled(controller.busy)
            Button(controller.login ? "关闭登录时启动" : "登录时启动") { controller.toggleLogin() }
            Button("刷新位置") { store.reload() }
                .onAppear { store.reload() }
            Divider()
            Button("退出 FileRoute") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .disabled(controller.busy)
        }
    }
}
