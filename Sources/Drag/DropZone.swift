import SwiftUI
import AppKit

@MainActor
final class DropZone: NSView {
    let item: FolderItem
    let mode: RouteMode
    let host: NSHostingView<TargetCard>
    var accept: (([URL], FolderItem, RouteMode) -> Bool)?
    private var inside = false

    init(item: FolderItem, mode: RouteMode) {
        self.item = item
        self.mode = mode
        host = NSHostingView(rootView: TargetCard(item: item, mode: mode, active: false))
        super.init(frame: NSRect(x: 0, y: 0, width: 310, height: 64))
        host.frame = bounds
        addSubview(host)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard item.status == .available, NSEvent.modifierFlags.contains(.command) else { return [] }
        let board = sender.draggingPasteboard
        guard board.types?.contains(.fileURL) == true, board.pasteboardItems?.isEmpty == false else {
            return []
        }
        let point = convert(sender.draggingLocation, from: nil)
        guard NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).contains(point) else {
            return []
        }
        let mask = sender.draggingSourceOperationMask
        if mask.contains(.generic) { return .generic }
        return mask.contains(mode.operation) ? mode.operation : []
    }

    private func highlight(_ on: Bool) {
        guard inside != on else { return }
        inside = on
        host.rootView = TargetCard(item: item, mode: mode, active: on)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let result = operation(for: sender)
        highlight(!result.isEmpty)
        return result
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { highlight(false) }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !operation(for: sender).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard !operation(for: sender).isEmpty else { return false }
        guard let urls = sender.draggingPasteboard.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
              ) as? [URL], !urls.isEmpty,
              urls.count == sender.draggingPasteboard.pasteboardItems?.count,
              urls.allSatisfy({ $0.isFileURL }) else {
            return false
        }
        return accept?(urls, item, mode) ?? false
    }
}
