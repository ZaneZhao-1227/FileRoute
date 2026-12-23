import AppKit

@MainActor
enum Dialogs {
    static func activate() {
        if #available(macOS 14, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
    }

    static func report(_ text: String) {
        activate()
        let dialog = NSAlert()
        dialog.messageText = "FileRoute"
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
