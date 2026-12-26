import AppKit

@MainActor
enum Dialogs {
    static func activate() {
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
    }

    static func alert(_ title: String, _ detail: String) -> NSAlert {
        activate()
        let dialog = NSAlert()
        dialog.messageText = title
        dialog.informativeText = detail
        return dialog
    }

    static func message(_ title: String, _ detail: String) {
        let dialog = alert(title, detail)
        dialog.addButton(withTitle: "好")
        dialog.runModal()
    }

    static func confirm(_ title: String, _ detail: String, _ action: String) -> Bool {
        let dialog = alert(title, detail)
        dialog.addButton(withTitle: action)
        dialog.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        return dialog.runModal() == .alertFirstButtonReturn
    }

    static func folderPicker() -> NSOpenPanel {
        activate()
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        return panel
    }

    static func report(_ text: String) {
        let dialog = alert("FileRoute", "")
        if text.count > 220 || text.contains("\n\n") {
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 420, height: 230))
            scroll.hasVerticalScroller = true
            let view = NSTextView(frame: scroll.bounds)
            view.isEditable = false
            view.isVerticallyResizable = true
            view.autoresizingMask = [.width]
            view.textContainer?.widthTracksTextView = true
            view.string = text
            view.font = .systemFont(ofSize: 13)
            scroll.documentView = view
            dialog.accessoryView = scroll
        } else {
            dialog.informativeText = text
        }
        dialog.addButton(withTitle: "好")
        dialog.runModal()
    }
}
