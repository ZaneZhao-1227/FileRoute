import SwiftUI

@main
@MainActor
struct FileRouteApp: App {
    @NSApplicationDelegateAdaptor(AppController.self) private var controller

    var body: some Scene {
        MenuBarExtra("FileRoute", systemImage: "folder") {
            FileRouteMenu(store: controller.store, controller: controller)
        }
    }
}
